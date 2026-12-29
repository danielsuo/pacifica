import Foundation
import Observation
import WatchConnectivity

/// Domain message carried from iPhone to the paired Apple Watch over `WatchConnectivity`.
enum WatchKeySyncMessage: Equatable, Sendable {
  case setPSK(Data)
  case deletePSK
}

/// Validated `WatchConnectivity` PSK sync payload with its monotonic sender timestamp.
struct WatchKeySyncEnvelope: Equatable, Sendable {
  let message: WatchKeySyncMessage
  let updatedAt: TimeInterval
}

/// Validation errors returned when encoding or decoding a `WatchConnectivity` PSK sync payload.
enum WatchKeySyncError: Error, Equatable, LocalizedError {
  case emptyPayload
  case missingOrInvalidVersion
  case unsupportedVersion(Int)
  case missingOrInvalidAction
  case unknownAction(String)
  case missingOrInvalidTimestamp
  case missingOrInvalidPSK
  case invalidPSKLength(expected: Int, actual: Int)
  case allZeroPSK
  case unexpectedPSKOnDelete

  var errorDescription: String? {
    switch self {
    case .emptyPayload:
      return "Watch key sync payload is empty."
    case .missingOrInvalidVersion:
      return "Watch key sync payload is missing a valid schema version."
    case .unsupportedVersion(let version):
      return "Unsupported watch key sync version \(version)."
    case .missingOrInvalidAction:
      return "Watch key sync payload is missing a valid action."
    case .unknownAction(let action):
      return "Unknown watch key sync action '\(action)'."
    case .missingOrInvalidTimestamp:
      return "Watch key sync payload is missing a valid timestamp."
    case .missingOrInvalidPSK:
      return "Watch key sync payload is missing key bytes."
    case .invalidPSKLength(let expected, let actual):
      return "Synced key must be \(expected) bytes (got \(actual))."
    case .allZeroPSK:
      return "All-zero synced key is rejected."
    case .unexpectedPSKOnDelete:
      return "Delete key sync payload must not contain key bytes."
    }
  }
}

/// Pure property-list codec and validator for `WatchConnectivity` PSK sync dictionaries.
enum WatchKeySyncPayload {
  static let schemaVersion = 1

  enum Keys {
    static let version = "v"
    static let action = "action"
    static let psk = "psk"
    static let updatedAt = "updated_at"
  }

  enum Actions {
    static let set = "set"
    static let delete = "delete"
    static let requestSync = "request_sync"
  }

  /// Validates that `key` is exactly 32 bytes and not all zeroes.
  static func validatePSK(_ key: Data) throws {
    guard key.count == KeychainPSKStore.keyLength else {
      throw WatchKeySyncError.invalidPSKLength(
        expected: KeychainPSKStore.keyLength,
        actual: key.count
      )
    }
    guard key.contains(where: { $0 != 0 }) else {
      throw WatchKeySyncError.allZeroPSK
    }
  }

  /// Encodes a validated PSK sync message into a `WatchConnectivity`-safe property-list dictionary.
  /// Delete payloads omit `psk` so `updateApplicationContext` clears any previously cached bytes.
  static func encode(
    _ message: WatchKeySyncMessage,
    updatedAt: Date = Date()
  ) throws -> [String: Any] {
    let timestamp = updatedAt.timeIntervalSince1970
    guard timestamp.isFinite, timestamp >= 0 else {
      throw WatchKeySyncError.missingOrInvalidTimestamp
    }

    switch message {
    case .setPSK(let key):
      try validatePSK(key)
      return [
        Keys.version: schemaVersion,
        Keys.action: Actions.set,
        Keys.psk: Data(key),
        Keys.updatedAt: timestamp,
      ]
    case .deletePSK:
      return [
        Keys.version: schemaVersion,
        Keys.action: Actions.delete,
        Keys.updatedAt: timestamp,
      ]
    }
  }

  /// Decodes and validates a raw `WatchConnectivity` dictionary into a typed envelope.
  static func decode(_ payload: [String: Any]) throws -> WatchKeySyncEnvelope {
    guard !payload.isEmpty else {
      throw WatchKeySyncError.emptyPayload
    }
    guard let version = parseStrictInt(payload[Keys.version]) else {
      throw WatchKeySyncError.missingOrInvalidVersion
    }
    guard version == schemaVersion else {
      throw WatchKeySyncError.unsupportedVersion(version)
    }
    guard let action = payload[Keys.action] as? String else {
      throw WatchKeySyncError.missingOrInvalidAction
    }
    guard let updatedAt = parseStrictDouble(payload[Keys.updatedAt]), updatedAt >= 0 else {
      throw WatchKeySyncError.missingOrInvalidTimestamp
    }

    switch action {
    case Actions.set:
      guard let key = payload[Keys.psk] as? Data else {
        throw WatchKeySyncError.missingOrInvalidPSK
      }
      try validatePSK(key)
      return WatchKeySyncEnvelope(message: .setPSK(Data(key)), updatedAt: updatedAt)
    case Actions.delete:
      guard payload[Keys.psk] == nil else {
        throw WatchKeySyncError.unexpectedPSKOnDelete
      }
      return WatchKeySyncEnvelope(message: .deletePSK, updatedAt: updatedAt)
    default:
      throw WatchKeySyncError.unknownAction(action)
    }
  }

  /// Encodes a watch-to-iPhone request asking the companion app to reply with the current PSK
  /// state.
  static func encodeSyncRequest() -> [String: Any] {
    [
      Keys.version: schemaVersion,
      Keys.action: Actions.requestSync,
    ]
  }

  /// Returns `true` when `message` is a valid v1 watch-to-iPhone sync request.
  static func isSyncRequest(_ message: [String: Any]) -> Bool {
    guard parseStrictInt(message[Keys.version]) == schemaVersion else { return false }
    return (message[Keys.action] as? String) == Actions.requestSync
  }

  private static func parseStrictInt(_ raw: Any?) -> Int? {
    guard let number = raw as? NSNumber else { return nil }
    guard CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
    return Int(exactly: number)
  }

  private static func parseStrictDouble(_ raw: Any?) -> Double? {
    guard let number = raw as? NSNumber else { return nil }
    guard CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
    let value = number.doubleValue
    return value.isFinite ? value : nil
  }
}

/// Synchronizes the 32-byte BLE PSK from iPhone to the paired Apple Watch over Apple's encrypted
/// `WatchConnectivity` transport.
///
/// The Watch stores the received key in its own local `KeychainPSKStore`
/// (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, `kSecAttrSynchronizable = false`) so it can
/// authenticate directly with `PacificaKey` over CoreBluetooth without the iPhone nearby.
@Observable
final class WatchKeySync: NSObject {
  static let shared = WatchKeySync()

  private enum DefaultsKeys {
    static let lastSentUpdatedAt = "watchSync.lastSentUpdatedAt"
    static let lastAppliedUpdatedAt = "watchSync.lastAppliedUpdatedAt"
  }

  // MARK: - Observable State

  private(set) var isSupported: Bool = WCSession.isSupported()
  private(set) var isActivated: Bool = false
  private(set) var isReachable: Bool = false
  private(set) var isPaired: Bool = false
  private(set) var isWatchAppInstalled: Bool = false
  private(set) var isSyncing: Bool = false
  private(set) var lastSyncAt: Date?
  private(set) var statusMessage: String?
  private(set) var statusIsError: Bool = false

  // MARK: - Dependencies

  @ObservationIgnored private let pskStore: PSKStoring
  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private var session: WCSession?
  @ObservationIgnored var onPSKChanged: (() -> Void)?

  init(
    pskStore: PSKStoring = KeychainPSKStore(),
    defaults: UserDefaults = .standard
  ) {
    self.pskStore = pskStore
    self.defaults = defaults
    super.init()
  }

  /// Whether `WCSession.default` has been attached by `start()`.
  var hasAttachedSession: Bool { session != nil }

  /// Whether the paired Apple Watch is ready to receive a PSK sync from iOS.
  var canSyncToWatch: Bool {
    isSupported && isActivated && isPaired && isWatchAppInstalled
  }

  /// Human-readable companion status shown in iOS Settings.
  var companionStatusLabel: String {
    if !isSupported { return "Unsupported" }
    if !isActivated { return "Starting..." }
    if !isPaired { return "Not Paired" }
    if !isWatchAppInstalled { return "App Not Installed" }
    return isReachable ? "Reachable" : "Paired (Background)"
  }

  /// Activates `WCSession.default` lazily (idempotent). Skips activation when unsupported or when
  /// running inside an XCTest host unless explicitly forced.
  func start(force: Bool = false) {
    guard session == nil else { return }
    guard WCSession.isSupported() else {
      isSupported = false
      return
    }
    if !force, ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
      return
    }
    let defaultSession = WCSession.default
    defaultSession.delegate = self
    session = defaultSession
    defaultSession.activate()
    refreshSessionState(defaultSession)
  }

  /// Builds the outgoing payload for the current Keychain state. Throws if the Keychain read fails
  /// so callers fail closed and never emit `.deletePSK` on a transient storage error.
  func buildCurrentPayload(now: Date = Date()) throws -> (
    message: WatchKeySyncMessage, payload: [String: Any]
  ) {
    let key = try pskStore.load()
    let message: WatchKeySyncMessage = key.map { .setPSK($0) } ?? .deletePSK
    let timestamp = nextTimestamp(now: now)
    let payload = try WatchKeySyncPayload.encode(message, updatedAt: timestamp)
    defaults.set(timestamp.timeIntervalSince1970, forKey: DefaultsKeys.lastSentUpdatedAt)
    return (message, payload)
  }

  /// Validates and applies an incoming PSK sync dictionary to `pskStore`. Returns `nil` when the
  /// payload is older than or equal to the last applied timestamp (deduplicating repeated
  /// deliveries and preventing a delayed `transferUserInfo` from resurrecting a deleted key).
  @discardableResult
  func applyIncomingPayload(_ payload: [String: Any]) throws -> WatchKeySyncMessage? {
    let envelope = try WatchKeySyncPayload.decode(payload)
    if let lastApplied = defaults.object(forKey: DefaultsKeys.lastAppliedUpdatedAt) as? Double,
      envelope.updatedAt <= lastApplied
    {
      return nil
    }

    switch envelope.message {
    case .setPSK(let key):
      try pskStore.save(key)
      statusMessage = "Key synced from iPhone."
    case .deletePSK:
      let hadKey = (try? pskStore.load()) != nil
      try pskStore.delete()
      statusMessage =
        hadKey ? "Key removed by iPhone." : "No pairing key on iPhone. Add one in Settings."
    }

    defaults.set(envelope.updatedAt, forKey: DefaultsKeys.lastAppliedUpdatedAt)
    lastSyncAt = Date()
    statusIsError = false
    onPSKChanged?()
    return envelope.message
  }

  #if os(iOS)
    /// Sends the current PSK (or a delete message when no PSK is stored) to the paired Apple Watch
    /// via `updateApplicationContext` and `transferUserInfo`.
    func syncCurrentKey(userInitiated: Bool = false) {
      start()
      guard isSupported else {
        if userInitiated {
          setStatus("Apple Watch sync is not supported on this device.", isError: true)
        }
        return
      }
      guard let session, session.activationState == .activated else {
        if userInitiated {
          setStatus("Connecting to Apple Watch. Try again in a moment.", isError: false)
        }
        return
      }
      refreshSessionState(session)
      guard session.isPaired else {
        if userInitiated {
          setStatus("No Apple Watch is paired with this iPhone.", isError: true)
        }
        return
      }
      guard session.isWatchAppInstalled else {
        if userInitiated {
          setStatus("Install PacificaKey on your Apple Watch to sync.", isError: true)
        }
        return
      }

      let built: (message: WatchKeySyncMessage, payload: [String: Any])
      do {
        built = try buildCurrentPayload()
      } catch {
        setStatus("Could not prepare key for Watch: \(error.localizedDescription)", isError: true)
        return
      }

      var contextError: Error?
      do {
        try session.updateApplicationContext(built.payload)
      } catch {
        contextError = error
      }

      for transfer in session.outstandingUserInfoTransfers {
        transfer.cancel()
      }
      session.transferUserInfo(built.payload)

      lastSyncAt = Date()
      if let contextError {
        setStatus(
          "Queued background sync (context update failed: \(contextError.localizedDescription)).",
          isError: false
        )
        return
      }

      switch built.message {
      case .setPSK:
        setStatus(
          session.isReachable
            ? "Pairing key sent to Apple Watch."
            : "Pairing key queued for Apple Watch.",
          isError: false
        )
      case .deletePSK:
        setStatus("Key removal queued for Apple Watch.", isError: false)
      }
    }
  #endif

  #if os(watchOS)
    /// Applies any non-empty `receivedApplicationContext` already cached by `WCSession`.
    @discardableResult
    func refreshFromReceivedContext() -> Bool {
      guard let session, session.activationState == .activated else { return false }
      let context = session.receivedApplicationContext
      guard !context.isEmpty else { return false }
      return handleIncomingPayload(context)
    }

    /// Checks cached `receivedApplicationContext` and, when the iPhone is reachable, requests an
    /// immediate PSK sync reply.
    func requestSyncFromPhone() {
      start()
      let appliedCached = refreshFromReceivedContext()
      guard let session, session.activationState == .activated else {
        setStatus("Starting WatchConnectivity. Try again shortly.", isError: false)
        return
      }
      refreshSessionState(session)
      guard session.isReachable else {
        if !appliedCached {
          setStatus("iPhone not reachable. Keep PacificaKey open nearby and retry.", isError: false)
        }
        return
      }

      isSyncing = true
      setStatus("Requesting key from iPhone...", isError: false)
      session.sendMessage(
        WatchKeySyncPayload.encodeSyncRequest(),
        replyHandler: { [weak self] reply in
          DispatchQueue.main.async {
            guard let self else { return }
            self.isSyncing = false
            if reply.isEmpty {
              self.setStatus("Could not read key from iPhone. Try again.", isError: true)
              return
            }
            _ = self.handleIncomingPayload(reply)
          }
        },
        errorHandler: { [weak self] error in
          DispatchQueue.main.async {
            guard let self else { return }
            self.isSyncing = false
            self.setStatus("Sync failed: \(error.localizedDescription)", isError: true)
          }
        }
      )
    }

    @discardableResult
    private func handleIncomingPayload(_ payload: [String: Any]) -> Bool {
      do {
        return try applyIncomingPayload(payload) != nil
      } catch {
        setStatus("Rejected synced key: \(error.localizedDescription)", isError: true)
        return false
      }
    }
  #endif

  private func nextTimestamp(now: Date) -> Date {
    let raw = now.timeIntervalSince1970
    let candidate = raw.isFinite ? max(0, raw) : 0
    let previous = defaults.object(forKey: DefaultsKeys.lastSentUpdatedAt) as? Double ?? 0
    let next = candidate > previous ? candidate : previous + 0.001
    return Date(timeIntervalSince1970: next)
  }

  private func refreshSessionState(_ session: WCSession) {
    let activated = session.activationState == .activated
    isActivated = activated
    isReachable = activated && session.isReachable
    #if os(iOS)
      isPaired = activated && session.isPaired
      isWatchAppInstalled = activated && session.isWatchAppInstalled
    #endif
  }

  private func setStatus(_ message: String, isError: Bool) {
    statusMessage = message
    statusIsError = isError
  }
}

// MARK: - WCSessionDelegate

extension WatchKeySync: WCSessionDelegate {
  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.refreshSessionState(session)
      if let error {
        self.setStatus("Watch sync unavailable: \(error.localizedDescription)", isError: true)
        return
      }
      guard activationState == .activated else { return }
      #if os(iOS)
        self.syncCurrentKey(userInitiated: false)
      #elseif os(watchOS)
        self.refreshFromReceivedContext()
      #endif
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    DispatchQueue.main.async { [weak self] in
      self?.refreshSessionState(session)
    }
  }

  #if os(iOS)
    func sessionWatchStateDidChange(_ session: WCSession) {
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        self.refreshSessionState(session)
        if session.activationState == .activated, session.isPaired, session.isWatchAppInstalled {
          self.syncCurrentKey(userInitiated: false)
        }
      }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {
      DispatchQueue.main.async { [weak self] in
        self?.refreshSessionState(session)
      }
    }

    func sessionDidDeactivate(_ session: WCSession) {
      session.activate()
    }

    func session(
      _ session: WCSession,
      didReceiveMessage message: [String: Any],
      replyHandler: @escaping ([String: Any]) -> Void
    ) {
      DispatchQueue.main.async { [weak self] in
        guard let self, WatchKeySyncPayload.isSyncRequest(message) else {
          replyHandler([:])
          return
        }
        do {
          let built = try self.buildCurrentPayload()
          self.lastSyncAt = Date()
          replyHandler(built.payload)
        } catch {
          self.setStatus(
            "Could not prepare key for Watch: \(error.localizedDescription)",
            isError: true
          )
          replyHandler([:])
        }
      }
    }
  #endif

  #if os(watchOS)
    func session(
      _ session: WCSession,
      didReceiveApplicationContext applicationContext: [String: Any]
    ) {
      DispatchQueue.main.async { [weak self] in
        guard let self, !applicationContext.isEmpty else { return }
        self.handleIncomingPayload(applicationContext)
      }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
      DispatchQueue.main.async { [weak self] in
        guard let self, !userInfo.isEmpty else { return }
        self.handleIncomingPayload(userInfo)
      }
    }
  #endif
}
