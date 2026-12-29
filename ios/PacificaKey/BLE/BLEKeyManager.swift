import CoreBluetooth
import Foundation
import Observation

/// High-level BLE connection lifecycle exposed to the UI and App Intents.
enum BLEConnectionState: Equatable, Sendable {
  case initializing
  case poweredOff
  case unauthorized
  case unsupported
  case scanning
  case connecting
  case discovering
  case ready

  var label: String {
    switch self {
    case .initializing: return "Starting Bluetooth"
    case .poweredOff: return "Bluetooth Off"
    case .unauthorized: return "Bluetooth Denied"
    case .unsupported: return "Bluetooth Unsupported"
    case .scanning: return "Scanning"
    case .connecting: return "Connecting"
    case .discovering: return "Syncing"
    case .ready: return "Connected"
    }
  }

  var isReady: Bool { self == .ready }
}

/// Errors surfaced by `BLEKeyManager` command execution and provisioning.
enum BLEKeyError: Error, Equatable, LocalizedError {
  case missingPSK
  case bluetoothUnavailable(String)
  case notConnected
  case connectionTimedOut
  case commandTimedOut
  case disconnected
  case writeFailed(String)
  case firmwareRejected(CommandStatus)
  case protocolError(ProtocolError)
  case queueFull
  case counterExhausted

  var errorDescription: String? {
    switch self {
    case .missingPSK:
      #if os(watchOS)
        return "No pairing key synced. Open PacificaKey on iPhone to sync your key."
      #else
        return "No pairing key configured. Add your 32-byte PSK in Settings."
      #endif
    case .bluetoothUnavailable(let reason):
      return reason
    case .notConnected:
      return "Not connected to PacificaKey."
    case .connectionTimedOut:
      return "Could not reach PacificaKey in time. Move closer and try again."
    case .commandTimedOut:
      return "Command timed out waiting for a response from PacificaKey."
    case .disconnected:
      return "Disconnected from PacificaKey before the command finished."
    case .writeFailed(let detail):
      return "BLE write failed: \(detail)"
    case .firmwareRejected(let status):
      return status.message
    case .protocolError(let error):
      return error.localizedDescription
    case .queueFull:
      return "Too many commands queued. Please wait a moment."
    case .counterExhausted:
      return "Command replay counter exhausted. Power-cycle the PacificaKey module."
    }
  }
}

/// Recent user-visible command feedback banner state.
struct CommandFeedback: Equatable, Sendable {
  let id: UUID
  let command: PacificaCommand
  let succeeded: Bool
  let message: String
  let timestamp: Date
}

/// CoreBluetooth central manager for `PacificaKey`.
///
/// All CoreBluetooth callbacks and timers execute on the main dispatch queue. Implements
/// `bluetooth-central` state restoration, automatic scan/reconnect, a serialized challenge-response
/// command queue with timeout and single retry on stale challenge (`ERR_BAD_MAC` / `ERR_REPLAY`),
/// live RSSI polling, proximity automation, and periodic `PING` drive-session keepalives.
@Observable
final class BLEKeyManager: NSObject {
  static let shared = BLEKeyManager()

  #if os(iOS)
    static let restoreIdentifier = "com.danielsuo.pacificakey.central"
  #endif
  static let serviceUUID = CBUUID(string: PacificaProtocol.serviceUUIDString)
  static let commandUUID = CBUUID(string: PacificaProtocol.commandUUIDString)
  static let statusUUID = CBUUID(string: PacificaProtocol.statusUUIDString)
  static let challengeUUID = CBUUID(string: PacificaProtocol.challengeUUIDString)

  private static let maxQueueDepth = 8
  private static let maxAttempts = 2
  private static let commandTimeoutSeconds: TimeInterval = 4.0
  private static let statusReadFallbackSeconds: TimeInterval = 0.6
  private static let foregroundRSSIInterval: TimeInterval = 1.5
  private static let backgroundRSSIInterval: TimeInterval = 3.0
  private static let keepaliveInterval: TimeInterval = 90.0
  private static let reconnectDelaySeconds: TimeInterval = 1.0
  #if os(watchOS)
    private static let unauthorizedMessage =
      "Bluetooth permission is denied. Enable it in Settings."
  #else
    private static let unauthorizedMessage =
      "Bluetooth permission is denied. Enable it in iOS Settings."
  #endif

  // MARK: - Observable UI State

  private(set) var connectionState: BLEConnectionState = .initializing
  private(set) var peripheralName: String?
  private(set) var status: StatusFrame?
  private(set) var statusReceivedAt: Date?
  private(set) var liveRSSI: Int?
  private(set) var smoothedRSSI: Double?
  private(set) var proximityZone: ProximityZone = .unknown
  private(set) var proximityPending: ProximityPendingTransition?
  private(set) var hasPSK: Bool = false
  private(set) var pskFingerprint: String?
  private(set) var activeCommand: PacificaCommand?
  private(set) var lastFeedback: CommandFeedback?
  private(set) var lastErrorMessage: String?

  // MARK: - Dependencies & Internal State

  @ObservationIgnored let settings: AppSettings
  @ObservationIgnored private let pskStore: PSKStoring
  @ObservationIgnored private var cachedPSK: Data?
  @ObservationIgnored private var central: CBCentralManager?
  @ObservationIgnored private var peripheral: CBPeripheral?
  @ObservationIgnored private var commandCharacteristic: CBCharacteristic?
  @ObservationIgnored private var statusCharacteristic: CBCharacteristic?
  @ObservationIgnored private var challengeCharacteristic: CBCharacteristic?

  @ObservationIgnored private var latestChallenge: ChallengeFrame?
  @ObservationIgnored private var localNextCounter: UInt32 = 1
  @ObservationIgnored private var lastAcceptedCounter: UInt32 = 0
  @ObservationIgnored private var proximityEngine: ProximityEngine
  @ObservationIgnored private var isForeground: Bool = true

  @ObservationIgnored private var commandQueue: [QueuedCommand] = []
  @ObservationIgnored private var inFlight: QueuedCommand?
  @ObservationIgnored private var commandTimeoutTimer: Timer?
  @ObservationIgnored private var statusFallbackTimer: Timer?
  @ObservationIgnored private var rssiTimer: Timer?
  @ObservationIgnored private var keepaliveTimer: Timer?
  @ObservationIgnored private var lastKeepaliveAt: Date?
  @ObservationIgnored private var reconnectTimer: Timer?
  @ObservationIgnored private var readyWaiters: [UUID: ReadyWaiter] = [:]

  private enum CommandPhase {
    case awaitingChallenge
    case awaitingStatus
  }

  private struct QueuedCommand {
    let id = UUID()
    let command: PacificaCommand
    let isAutomatic: Bool
    var attempts: Int = 0
    var phase: CommandPhase = .awaitingChallenge
    var sentCounter: UInt32?
    var sentNonce: Data?
    var writeAcknowledged: Bool = false
    var challengeRotated: Bool = false
    let continuation: CheckedContinuation<StatusFrame, Error>
  }

  private struct ReadyWaiter {
    let continuation: CheckedContinuation<Void, Error>
    let timer: Timer
  }

  init(
    settings: AppSettings = .shared,
    pskStore: PSKStoring = KeychainPSKStore()
  ) {
    self.settings = settings
    self.pskStore = pskStore
    self.proximityEngine = ProximityEngine(config: settings.proximityConfig)
    super.init()

    settings.onProximityConfigChanged = { [weak self] config in
      self?.applyProximityConfig(config)
    }
    reloadPSK()
  }

  // MARK: - Lifecycle

  /// Starts the `CBCentralManager` lazily (idempotent). Skips starting when running inside an
  /// XCTest host unless explicitly forced.
  func start(force: Bool = false) {
    guard central == nil else { return }
    if !force, ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
      connectionState = .unsupported
      return
    }
    #if os(iOS)
      let options: [String: Any] = [
        CBCentralManagerOptionRestoreIdentifierKey: Self.restoreIdentifier,
        CBCentralManagerOptionShowPowerAlertKey: true,
      ]
    #else
      let options: [String: Any] = [
        CBCentralManagerOptionShowPowerAlertKey: true
      ]
    #endif
    central = CBCentralManager(
      delegate: self,
      queue: .main,
      options: options
    )
  }

  func setForeground(_ foreground: Bool) {
    guard isForeground != foreground else { return }
    isForeground = foreground
    refreshRSSITimer()
    if connectionState == .scanning, let central, central.state == .poweredOn {
      central.stopScan()
      #if os(watchOS)
        if foreground || !readyWaiters.isEmpty {
          connectOrScan()
        }
      #else
        beginScanning()
      #endif
    } else if foreground, connectionState == .ready, let peripheral, let statusCharacteristic {
      peripheral.readValue(for: statusCharacteristic)
      peripheral.readRSSI()
    }
  }

  /// Forces a fresh reconnect/scan cycle and clears any transient error banner.
  func reconnect() {
    lastErrorMessage = nil
    start()
    guard let central, central.state == .poweredOn else { return }
    reconnectTimer?.invalidate()
    reconnectTimer = nil
    if let peripheral, peripheral.state == .connected || peripheral.state == .connecting {
      central.cancelPeripheralConnection(peripheral)
    } else {
      connectOrScan()
    }
  }

  /// Forgets the saved peripheral identifier and starts scanning for any advertising `PacificaKey`
  /// module.
  func forgetSavedPeripheral() {
    settings.lastPeripheralUUID = nil
    reconnectTimer?.invalidate()
    reconnectTimer = nil
    let previous = peripheral
    self.peripheral = nil
    peripheralName = nil
    if let central, let previous,
      previous.state == .connected || previous.state == .connecting
    {
      central.cancelPeripheralConnection(previous)
    }
    resetSessionState()
    failAllPending(with: .disconnected)
    if let central, central.state == .poweredOn {
      beginScanning()
    }
  }

  func clearError() {
    lastErrorMessage = nil
  }

  /// Computes the live remaining fob-power countdown based on the most recent `StatusFrame` and
  /// elapsed wall-clock time.
  func estimatedFobRemainingSeconds(at now: Date = Date()) -> Int {
    guard let status, status.isFobPowered, status.fobRemainingSeconds > 0 else {
      return 0
    }
    guard let receivedAt = statusReceivedAt else {
      return Int(status.fobRemainingSeconds)
    }
    let elapsed = max(0, Int(now.timeIntervalSince(receivedAt)))
    return max(0, Int(status.fobRemainingSeconds) - elapsed)
  }

  // MARK: - PSK Provisioning

  func reloadPSK() {
    do {
      if let key = try pskStore.load() {
        cachedPSK = key
        hasPSK = true
        pskFingerprint = KeychainPSKStore.fingerprint(of: key)
      } else {
        cachedPSK = nil
        hasPSK = false
        pskFingerprint = nil
      }
    } catch {
      cachedPSK = nil
      hasPSK = false
      pskFingerprint = nil
      lastErrorMessage = error.localizedDescription
    }
    refreshKeepaliveTimer()
  }

  func savePSK(fromRawInput rawInput: String) throws {
    let key = try PSKParser.parse(rawInput)
    try pskStore.save(key)
    cachedPSK = key
    hasPSK = true
    pskFingerprint = KeychainPSKStore.fingerprint(of: key)
    lastErrorMessage = nil
    refreshKeepaliveTimer()
  }

  func deletePSK() throws {
    try pskStore.delete()
    cachedPSK = nil
    hasPSK = false
    pskFingerprint = nil
    refreshKeepaliveTimer()
  }

  // MARK: - Command Dispatch

  /// Whether the UI should allow triggering `command` right now. `FOB_POWER(0)` remains enabled as
  /// an emergency kill whenever connected with a PSK, even while busy or in LVD lockout.
  func canSend(_ command: PacificaCommand) -> Bool {
    guard connectionState.isReady, hasPSK else { return false }
    if command == .fobPower(enabled: false) {
      return true
    }
    if status?.isLVDActive == true, command.isBlockedByLVD {
      return false
    }
    if status?.isBusy == true || activeCommand != nil {
      return false
    }
    return true
  }

  /// Enqueues an authenticated command. When `waitForConnection > 0` (used by App Intents), waits
  /// up to that duration for `PacificaKey` to reconnect.
  @MainActor
  @discardableResult
  func send(
    _ command: PacificaCommand,
    waitForConnection: TimeInterval = 0,
    isAutomatic: Bool = false
  ) async throws -> StatusFrame {
    // Validate payload bounds before touching BLE.
    do {
      _ = try command.encodedPayload()
    } catch let error as ProtocolError {
      let wrapped = BLEKeyError.protocolError(error)
      recordFailureIfInteractive(command: command, error: wrapped, isAutomatic: isAutomatic)
      throw wrapped
    }

    if cachedPSK == nil {
      reloadPSK()
    }
    guard cachedPSK != nil else {
      recordFailureIfInteractive(command: command, error: .missingPSK, isAutomatic: isAutomatic)
      throw BLEKeyError.missingPSK
    }

    start()

    if connectionState != .ready {
      guard waitForConnection > 0 else {
        let error = unavailableError() ?? .notConnected
        recordFailureIfInteractive(command: command, error: error, isAutomatic: isAutomatic)
        throw error
      }
      if let error = unavailableError() {
        recordFailureIfInteractive(command: command, error: error, isAutomatic: isAutomatic)
        throw error
      }
      if let central, central.state == .poweredOn, connectionState == .scanning {
        connectOrScan()
      }
      do {
        try await waitUntilReady(timeout: waitForConnection)
      } catch let error as BLEKeyError {
        recordFailureIfInteractive(command: command, error: error, isAutomatic: isAutomatic)
        throw error
      }
    }

    guard commandQueue.count < Self.maxQueueDepth else {
      recordFailureIfInteractive(command: command, error: .queueFull, isAutomatic: isAutomatic)
      throw BLEKeyError.queueFull
    }

    return try await withCheckedThrowingContinuation { continuation in
      let item = QueuedCommand(
        command: command,
        isAutomatic: isAutomatic,
        continuation: continuation
      )
      commandQueue.append(item)
      pumpQueue()
    }
  }

  /// Sends the current `AppSettings` drive timeout and LVD threshold via `SET_CONFIG`.
  @MainActor
  @discardableResult
  func pushVehicleConfig() async throws -> StatusFrame {
    try await send(
      .setConfig(
        driveTimeoutSeconds: settings.driveTimeoutSeconds,
        lvdMillivolts: settings.lvdMillivoltsUInt16
      )
    )
  }

  private func unavailableError() -> BLEKeyError? {
    switch connectionState {
    case .poweredOff:
      return .bluetoothUnavailable("Bluetooth is turned off.")
    case .unauthorized:
      return .bluetoothUnavailable(Self.unauthorizedMessage)
    case .unsupported:
      return .bluetoothUnavailable("Bluetooth Low Energy is not supported on this device.")
    default:
      return nil
    }
  }

  @MainActor
  private func waitUntilReady(timeout: TimeInterval) async throws {
    if connectionState == .ready { return }
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
      let id = UUID()
      let timer = Timer.scheduledTimer(withTimeInterval: timeout, repeats: false) { [weak self] _ in
        guard let self, let waiter = self.readyWaiters.removeValue(forKey: id) else { return }
        waiter.continuation.resume(throwing: BLEKeyError.connectionTimedOut)
      }
      readyWaiters[id] = ReadyWaiter(continuation: continuation, timer: timer)
    }
  }

  private func resolveReadyWaiters(with result: Result<Void, BLEKeyError>) {
    let waiters = readyWaiters.values
    readyWaiters.removeAll()
    for waiter in waiters {
      waiter.timer.invalidate()
      switch result {
      case .success:
        waiter.continuation.resume()
      case .failure(let error):
        waiter.continuation.resume(throwing: error)
      }
    }
  }

  // MARK: - Queue & Challenge-Response Engine

  private func pumpQueue() {
    guard inFlight == nil, !commandQueue.isEmpty else { return }
    guard connectionState == .ready else {
      failAllPending(with: .notConnected)
      return
    }

    var next = commandQueue.removeFirst()
    if !next.isAutomatic {
      activeCommand = next.command
      lastErrorMessage = nil
    }

    if let challenge = latestChallenge {
      inFlight = next
      transmitInFlight(using: challenge)
    } else {
      next.phase = .awaitingChallenge
      inFlight = next
      requestFreshChallenge()
    }
  }

  private func requestFreshChallenge() {
    guard let peripheral, let challengeCharacteristic else {
      completeInFlight(with: .failure(.notConnected))
      return
    }
    latestChallenge = nil
    inFlight?.phase = .awaitingChallenge
    inFlight?.writeAcknowledged = false
    inFlight?.challengeRotated = false
    statusFallbackTimer?.invalidate()
    statusFallbackTimer = nil
    armCommandTimeout()
    peripheral.readValue(for: challengeCharacteristic)
  }

  private func transmitInFlight(using challenge: ChallengeFrame) {
    guard var current = inFlight else { return }
    guard let peripheral, let commandCharacteristic else {
      completeInFlight(with: .failure(.notConnected))
      return
    }
    guard let psk = cachedPSK else {
      completeInFlight(with: .failure(.missingPSK))
      return
    }

    if lastAcceptedCounter == UInt32.max && challenge.minCounter == UInt32.max {
      completeInFlight(with: .failure(.counterExhausted))
      return
    }
    let counter = max(localNextCounter, challenge.minCounter)

    let frame: Data
    do {
      frame = try PacificaProtocol.encodeCommand(
        current.command,
        counter: counter,
        nonce: challenge.nonce,
        psk: psk
      )
    } catch let error as ProtocolError {
      completeInFlight(with: .failure(.protocolError(error)))
      return
    } catch {
      completeInFlight(with: .failure(.writeFailed(error.localizedDescription)))
      return
    }

    // Consume the challenge so the next queued command waits for rotation.
    latestChallenge = nil
    current.attempts += 1
    current.phase = .awaitingStatus
    current.sentCounter = counter
    current.sentNonce = challenge.nonce
    current.writeAcknowledged = false
    current.challengeRotated = false
    inFlight = current

    armCommandTimeout()
    peripheral.writeValue(frame, for: commandCharacteristic, type: .withResponse)
  }

  private func armCommandTimeout() {
    commandTimeoutTimer?.invalidate()
    commandTimeoutTimer = Timer.scheduledTimer(
      withTimeInterval: Self.commandTimeoutSeconds,
      repeats: false
    ) { [weak self] _ in
      guard let self, let current = self.inFlight else { return }
      if current.attempts + 1 < Self.maxAttempts, current.phase == .awaitingChallenge {
        self.inFlight?.attempts += 1
        self.requestFreshChallenge()
      } else {
        self.completeInFlight(with: .failure(.commandTimedOut))
      }
    }
  }

  private func scheduleStatusReadFallback() {
    statusFallbackTimer?.invalidate()
    statusFallbackTimer = Timer.scheduledTimer(
      withTimeInterval: Self.statusReadFallbackSeconds,
      repeats: false
    ) { [weak self] _ in
      guard let self, self.inFlight?.phase == .awaitingStatus, let peripheral = self.peripheral
      else { return }
      if self.latestChallenge == nil, let challengeCharacteristic = self.challengeCharacteristic {
        peripheral.readValue(for: challengeCharacteristic)
      }
      if let statusCharacteristic = self.statusCharacteristic {
        peripheral.readValue(for: statusCharacteristic)
      }
    }
  }

  private func evaluateInFlightStatus(_ frame: StatusFrame) {
    guard let current = inFlight, current.phase == .awaitingStatus else { return }

    let result = frame.lastStatus
    if result == .ok {
      if let sent = current.sentCounter {
        advanceCounter(afterAccepting: sent)
      }
      if !current.isAutomatic {
        if current.command == .unlock {
          proximityEngine.recordManualAction(.unlock, at: Date())
          syncProximityState()
        } else if current.command == .lock {
          proximityEngine.recordManualAction(.lock, at: Date())
          syncProximityState()
        }
      }
      completeInFlight(with: .success(frame))
      return
    }

    if result.shouldRetryWithFreshChallenge, current.attempts < Self.maxAttempts {
      requestFreshChallenge()
      return
    }

    // Firmware commits counter & rotates nonce on authenticated commands even
    // when execution returns busy, LVD lockout, invalid payload, or unknown opcode.
    switch result {
    case .unknownOpcode, .invalidPayload, .busy, .lvdLockout:
      if let sent = current.sentCounter {
        advanceCounter(afterAccepting: sent)
      }
    default:
      break
    }

    completeInFlight(with: .failure(.firmwareRejected(result)))
  }

  private func advanceCounter(afterAccepting counter: UInt32) {
    lastAcceptedCounter = max(lastAcceptedCounter, counter)
    let next = counter == UInt32.max ? UInt32.max : counter + 1
    localNextCounter = max(localNextCounter, next)
  }

  private func completeInFlight(with result: Result<StatusFrame, BLEKeyError>) {
    commandTimeoutTimer?.invalidate()
    commandTimeoutTimer = nil
    statusFallbackTimer?.invalidate()
    statusFallbackTimer = nil

    guard let finished = inFlight else { return }
    inFlight = nil
    if !finished.isAutomatic {
      activeCommand = nil
    }

    switch result {
    case .success(let frame):
      if !finished.isAutomatic {
        lastFeedback = CommandFeedback(
          id: UUID(),
          command: finished.command,
          succeeded: true,
          message: "\(finished.command.displayName) sent",
          timestamp: Date()
        )
      }
      finished.continuation.resume(returning: frame)
    case .failure(let error):
      recordFailureIfInteractive(
        command: finished.command,
        error: error,
        isAutomatic: finished.isAutomatic
      )
      finished.continuation.resume(throwing: error)
    }

    pumpQueue()
  }

  private func failAllPending(with error: BLEKeyError) {
    commandTimeoutTimer?.invalidate()
    commandTimeoutTimer = nil
    statusFallbackTimer?.invalidate()
    statusFallbackTimer = nil

    if let current = inFlight {
      inFlight = nil
      if !current.isAutomatic {
        activeCommand = nil
        recordFailureIfInteractive(command: current.command, error: error, isAutomatic: false)
      }
      current.continuation.resume(throwing: error)
    }
    let remaining = commandQueue
    commandQueue.removeAll()
    for item in remaining {
      item.continuation.resume(throwing: error)
    }
  }

  private func recordFailureIfInteractive(
    command: PacificaCommand,
    error: BLEKeyError,
    isAutomatic: Bool
  ) {
    guard !isAutomatic else { return }
    let text = error.localizedDescription
    lastErrorMessage = text
    lastFeedback = CommandFeedback(
      id: UUID(),
      command: command,
      succeeded: false,
      message: text,
      timestamp: Date()
    )
  }

  // MARK: - Connection & Discovery Helpers

  private func connectOrScan() {
    guard let central, central.state == .poweredOn else { return }

    if let existing = peripheral {
      existing.delegate = self
      switch existing.state {
      case .connected:
        connectionState = .discovering
        existing.discoverServices([Self.serviceUUID])
        return
      case .connecting:
        connectionState = .connecting
        return
      default:
        break
      }
    }

    let alreadyConnected = central.retrieveConnectedPeripherals(withServices: [Self.serviceUUID])
    if let match = alreadyConnected.first {
      attachAndConnect(match)
      return
    }

    if let savedID = settings.lastPeripheralUUID,
      let known = central.retrievePeripherals(withIdentifiers: [savedID]).first
    {
      attachAndConnect(known)
      return
    }

    beginScanning()
  }

  private func beginScanning() {
    guard let central, central.state == .poweredOn else { return }
    connectionState = .scanning
    central.scanForPeripherals(
      withServices: [Self.serviceUUID],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: isForeground]
    )
  }

  private func attachAndConnect(_ target: CBPeripheral) {
    guard let central else { return }
    central.stopScan()
    peripheral = target
    peripheralName = target.name ?? PacificaProtocol.deviceName
    settings.lastPeripheralUUID = target.identifier
    target.delegate = self
    connectionState = .connecting
    central.connect(target, options: nil)
  }

  private func resetSessionState() {
    commandCharacteristic = nil
    statusCharacteristic = nil
    challengeCharacteristic = nil
    latestChallenge = nil
    localNextCounter = 1
    lastAcceptedCounter = 0
    liveRSSI = nil
    rssiTimer?.invalidate()
    rssiTimer = nil
    keepaliveTimer?.invalidate()
    keepaliveTimer = nil
    lastKeepaliveAt = nil
    proximityEngine.handleDisconnect()
    syncProximityState()
  }

  private func scheduleReconnect() {
    reconnectTimer?.invalidate()
    reconnectTimer = nil
    guard isForeground else {
      #if os(watchOS)
        if !readyWaiters.isEmpty {
          connectOrScan()
        }
      #else
        // Queue central.connect immediately before iOS re-suspends the app.
        connectOrScan()
      #endif
      return
    }
    reconnectTimer = Timer.scheduledTimer(
      withTimeInterval: Self.reconnectDelaySeconds,
      repeats: false
    ) { [weak self] _ in
      self?.connectOrScan()
    }
  }

  private func checkReadyTransition() {
    guard connectionState == .discovering,
      commandCharacteristic != nil,
      statusCharacteristic != nil,
      challengeCharacteristic != nil,
      latestChallenge != nil
    else { return }

    connectionState = .ready
    refreshRSSITimer()
    refreshKeepaliveTimer()
    peripheral?.readRSSI()
    resolveReadyWaiters(with: .success(()))
    pumpQueue()
  }

  // MARK: - RSSI, Proximity & Keepalive

  private func applyProximityConfig(_ config: ProximityConfig) {
    proximityEngine.updateConfig(config)
    syncProximityState()
    refreshRSSITimer()
  }

  private func syncProximityState() {
    smoothedRSSI = proximityEngine.smoothedRSSI
    proximityZone = proximityEngine.zone
    proximityPending = proximityEngine.pending
  }

  private func refreshRSSITimer() {
    rssiTimer?.invalidate()
    rssiTimer = nil
    guard connectionState == .ready else { return }
    let interval: TimeInterval
    if isForeground {
      interval = Self.foregroundRSSIInterval
    } else if settings.proximityEnabled {
      interval = Self.backgroundRSSIInterval
    } else {
      return
    }
    rssiTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
      guard let self, self.connectionState == .ready else { return }
      self.peripheral?.readRSSI()
    }
  }

  private func refreshKeepaliveTimer() {
    let shouldRun =
      connectionState == .ready
      && hasPSK
      && (status?.isDriveActive == true)
    if !shouldRun {
      keepaliveTimer?.invalidate()
      keepaliveTimer = nil
      lastKeepaliveAt = nil
      return
    }
    if lastKeepaliveAt == nil {
      lastKeepaliveAt = Date()
    }
    guard keepaliveTimer == nil else { return }
    keepaliveTimer = Timer.scheduledTimer(
      withTimeInterval: Self.keepaliveInterval,
      repeats: true
    ) { [weak self] _ in
      self?.sendKeepaliveIfDue()
    }
  }

  private func sendKeepaliveIfDue(now: Date = Date()) {
    guard connectionState == .ready,
      hasPSK,
      status?.isDriveActive == true,
      inFlight == nil
    else { return }
    if settings.proximityEnabled && proximityEngine.zone == .far {
      return
    }
    if let last = lastKeepaliveAt, now.timeIntervalSince(last) < Self.keepaliveInterval {
      return
    }
    lastKeepaliveAt = now
    Task { @MainActor [weak self] in
      _ = try? await self?.send(.ping, isAutomatic: true)
    }
  }

  private func handleConnectedRSSI(_ rssi: Int) {
    guard rssi != ProximityEngine.unavailableRSSI,
      ProximityEngine.validRSSIRange.contains(rssi)
    else { return }
    liveRSSI = rssi

    // Only advance automated proximity transitions when ready and able to send.
    guard connectionState == .ready, hasPSK, status?.isLVDActive != true else {
      return
    }
    let action = proximityEngine.ingest(rssi: rssi, at: Date())
    syncProximityState()

    guard let action else { return }
    let command: PacificaCommand = (action == .unlock) ? .unlock : .lock
    Task { @MainActor [weak self] in
      _ = try? await self?.send(command, isAutomatic: false)
    }
  }
}

// MARK: - CBCentralManagerDelegate

extension BLEKeyManager: CBCentralManagerDelegate {
  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    switch central.state {
    case .poweredOn:
      connectOrScan()
    case .poweredOff:
      connectionState = .poweredOff
      resetSessionState()
      let err = BLEKeyError.bluetoothUnavailable("Bluetooth is turned off.")
      failAllPending(with: err)
      resolveReadyWaiters(with: .failure(err))
    case .unauthorized:
      connectionState = .unauthorized
      resetSessionState()
      let err = BLEKeyError.bluetoothUnavailable(Self.unauthorizedMessage)
      failAllPending(with: err)
      resolveReadyWaiters(with: .failure(err))
    case .unsupported:
      connectionState = .unsupported
      resetSessionState()
      let err = BLEKeyError.bluetoothUnavailable(
        "Bluetooth Low Energy is not supported on this device."
      )
      failAllPending(with: err)
      resolveReadyWaiters(with: .failure(err))
    case .resetting, .unknown:
      connectionState = .initializing
      resetSessionState()
      failAllPending(with: .disconnected)
    @unknown default:
      connectionState = .initializing
    }
  }

  #if os(iOS)
    func centralManager(
      _ central: CBCentralManager,
      willRestoreState dict: [String: Any]
    ) {
      guard let restored = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral],
        let first = restored.first
      else { return }
      peripheral = first
      peripheralName = first.name ?? PacificaProtocol.deviceName
      settings.lastPeripheralUUID = first.identifier
      first.delegate = self
    }
  #endif

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi: NSNumber
  ) {
    let rssiValue = rssi.intValue
    if rssiValue != ProximityEngine.unavailableRSSI,
      ProximityEngine.validRSSIRange.contains(rssiValue)
    {
      liveRSSI = rssiValue
    }
    if let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String {
      peripheralName = localName
    }
    guard connectionState == .scanning else { return }
    attachAndConnect(peripheral)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheralName = peripheral.name ?? PacificaProtocol.deviceName
    peripheral.delegate = self
    connectionState = .discovering
    commandCharacteristic = nil
    statusCharacteristic = nil
    challengeCharacteristic = nil
    latestChallenge = nil
    peripheral.discoverServices([Self.serviceUUID])
  }

  func centralManager(
    _ central: CBCentralManager,
    didFailToConnect peripheral: CBPeripheral,
    error: Error?
  ) {
    resetSessionState()
    if let error {
      lastErrorMessage = "Connection failed: \(error.localizedDescription)"
    }
    // Fall back to scanning in case the saved peripheral is no longer reachable.
    self.peripheral = nil
    beginScanning()
  }

  func centralManager(
    _ central: CBCentralManager,
    didDisconnectPeripheral peripheral: CBPeripheral,
    error: Error?
  ) {
    guard peripheral.identifier == self.peripheral?.identifier else { return }
    resetSessionState()
    failAllPending(with: .disconnected)
    if central.state == .poweredOn {
      connectionState = .scanning
      scheduleReconnect()
    }
  }
}

// MARK: - CBPeripheralDelegate

extension BLEKeyManager: CBPeripheralDelegate {
  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    if let error {
      lastErrorMessage = "Service discovery failed: \(error.localizedDescription)"
      central?.cancelPeripheralConnection(peripheral)
      return
    }
    guard let service = peripheral.services?.first(where: { $0.uuid == Self.serviceUUID }) else {
      lastErrorMessage = "PacificaKey GATT service not found on peripheral."
      central?.cancelPeripheralConnection(peripheral)
      return
    }
    peripheral.discoverCharacteristics(
      [Self.commandUUID, Self.statusUUID, Self.challengeUUID],
      for: service
    )
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    if let error {
      lastErrorMessage = "Characteristic discovery failed: \(error.localizedDescription)"
      central?.cancelPeripheralConnection(peripheral)
      return
    }
    for characteristic in service.characteristics ?? [] {
      switch characteristic.uuid {
      case Self.commandUUID:
        commandCharacteristic = characteristic
      case Self.statusUUID:
        statusCharacteristic = characteristic
        peripheral.setNotifyValue(true, for: characteristic)
        peripheral.readValue(for: characteristic)
      case Self.challengeUUID:
        challengeCharacteristic = characteristic
        peripheral.setNotifyValue(true, for: characteristic)
        peripheral.readValue(for: characteristic)
      default:
        break
      }
    }
    guard commandCharacteristic != nil,
      statusCharacteristic != nil,
      challengeCharacteristic != nil
    else {
      lastErrorMessage = "PacificaKey is missing required BLE characteristics."
      central?.cancelPeripheralConnection(peripheral)
      return
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    if let error {
      if characteristic.uuid == Self.challengeUUID {
        if inFlight?.phase == .awaitingChallenge {
          completeInFlight(with: .failure(.writeFailed(error.localizedDescription)))
        } else if connectionState == .discovering {
          lastErrorMessage = "Challenge read failed: \(error.localizedDescription)"
          central?.cancelPeripheralConnection(peripheral)
        }
      }
      return
    }
    guard let data = characteristic.value else { return }

    switch characteristic.uuid {
    case Self.challengeUUID:
      do {
        let challenge = try ChallengeFrame.decode(data)
        latestChallenge = challenge
        if inFlight?.phase == .awaitingChallenge {
          transmitInFlight(using: challenge)
        } else if var current = inFlight,
          current.phase == .awaitingStatus,
          challenge.nonce != current.sentNonce
        {
          current.challengeRotated = true
          inFlight = current
        }
        checkReadyTransition()
      } catch let error as ProtocolError {
        lastErrorMessage = error.localizedDescription
        if inFlight?.phase == .awaitingChallenge {
          completeInFlight(with: .failure(.protocolError(error)))
        } else if connectionState == .discovering {
          central?.cancelPeripheralConnection(peripheral)
        }
      } catch {
        lastErrorMessage = error.localizedDescription
        if connectionState == .discovering {
          central?.cancelPeripheralConnection(peripheral)
        }
      }

    case Self.statusUUID:
      do {
        let frame = try StatusFrame.decode(data)
        status = frame
        statusReceivedAt = Date()
        refreshKeepaliveTimer()

        if let current = inFlight,
          current.phase == .awaitingStatus,
          current.writeAcknowledged || current.challengeRotated
        {
          // Only evaluate Status frames arriving after the rotated Challenge or
          // write response so a prior periodic tick cannot mask a command result.
          evaluateInFlightStatus(frame)
        } else {
          // Also check keepalive on background Status notifications while Timers are suspended.
          sendKeepaliveIfDue()
        }
      } catch let error as ProtocolError {
        lastErrorMessage = error.localizedDescription
      } catch {
        lastErrorMessage = error.localizedDescription
      }

    default:
      break
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didWriteValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard characteristic.uuid == Self.commandUUID,
      var current = inFlight,
      current.phase == .awaitingStatus
    else { return }

    if let error {
      if current.attempts < Self.maxAttempts {
        requestFreshChallenge()
      } else {
        completeInFlight(with: .failure(.writeFailed(error.localizedDescription)))
      }
      return
    }

    current.writeAcknowledged = true
    inFlight = current
    scheduleStatusReadFallback()
  }

  func peripheral(_ peripheral: CBPeripheral, didReadRSSI rssi: NSNumber, error: Error?) {
    guard error == nil else { return }
    handleConnectedRSSI(rssi.intValue)
  }
}
