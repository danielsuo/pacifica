import CryptoKit
import Foundation

/// Canonical PacificaKey BLE wire protocol (v1), matching `protocol/PROTOCOL.md`. All multi-byte
/// integers are little-endian.
enum PacificaProtocol {
  static let version: UInt8 = 1
  static let deviceName = "PacificaKey"

  static let serviceUUIDString = "7C4A0001-6B3E-4F92-9A1D-E5B8F021C300"
  static let commandUUIDString = "7C4A0002-6B3E-4F92-9A1D-E5B8F021C300"
  static let statusUUIDString = "7C4A0003-6B3E-4F92-9A1D-E5B8F021C300"
  static let challengeUUIDString = "7C4A0004-6B3E-4F92-9A1D-E5B8F021C300"

  static let pskLength = 32
  static let nonceLength = 8
  static let headerLength = 7
  static let maxPayloadLength = 16
  static let hmacTruncatedLength = 16
  static let minCommandFrameLength = headerLength + hmacTruncatedLength  // 23
  static let maxCommandFrameLength = headerLength + maxPayloadLength + hmacTruncatedLength  // 39
  static let statusFrameLength = 16
  static let challengeFrameLength = 12

  /// Peripheral-reported RSSI sentinel meaning no RSSI sample is available.
  static let unavailableRSSI: Int8 = 127

  /// `SET_CONFIG` bounds and defaults from `protocol/PROTOCOL.md` §4.
  static let driveTimeoutSecondsRange: ClosedRange<UInt16> = 30...7200
  static let defaultDriveTimeoutSeconds: UInt16 = 900
  static let lvdMillivoltsRange: ClosedRange<UInt16> = 10_500...13_000
  static let defaultLVDMillivolts: UInt16 = 11_800
  static let lvdHysteresisMillivolts: UInt16 = 300

  /// Builds the exact `mac_input` byte sequence:
  /// `nonce_8B || version || opcode || counter_le || payload_len || payload`.
  static func buildMACInput(
    nonce: Data,
    version: UInt8 = Self.version,
    opcode: UInt8,
    counter: UInt32,
    payload: Data
  ) throws -> Data {
    guard nonce.count == nonceLength else {
      throw ProtocolError.invalidNonceLength(nonce.count)
    }
    guard payload.count <= maxPayloadLength else {
      throw ProtocolError.payloadTooLong(payload.count)
    }
    var input = Data(capacity: nonceLength + headerLength + payload.count)
    input.append(nonce)
    input.append(
      buildHeaderAndPayload(version: version, opcode: opcode, counter: counter, payload: payload))
    return input
  }

  /// Computes `HMAC-SHA256(psk_32B, mac_input)[0..16]`.
  static func computeTruncatedHMAC(psk: Data, macInput: Data) throws -> Data {
    guard psk.count == pskLength else {
      throw ProtocolError.invalidPSKLength(psk.count)
    }
    let key = SymmetricKey(data: psk)
    let mac = HMAC<SHA256>.authenticationCode(for: macInput, using: key)
    return Data(mac.prefix(hmacTruncatedLength))
  }

  /// Encodes and signs a typed `PacificaCommand` into a `23..=39` byte frame.
  static func encodeCommand(
    _ command: PacificaCommand,
    counter: UInt32,
    nonce: Data,
    psk: Data
  ) throws -> Data {
    let payload = try command.encodedPayload()
    return try encodeRawCommand(
      opcode: command.opcode.rawValue,
      counter: counter,
      payload: payload,
      nonce: nonce,
      psk: psk
    )
  }

  /// Encodes and signs a raw command frame:
  /// `[version:u8=1][opcode:u8][counter:u32 LE][payload_len:u8][payload:0..16B][hmac_trunc:16B]`.
  static func encodeRawCommand(
    version: UInt8 = Self.version,
    opcode: UInt8,
    counter: UInt32,
    payload: Data,
    nonce: Data,
    psk: Data
  ) throws -> Data {
    guard version == Self.version else {
      throw ProtocolError.unsupportedVersion(version)
    }
    guard psk.count == pskLength else {
      throw ProtocolError.invalidPSKLength(psk.count)
    }
    guard nonce.count == nonceLength else {
      throw ProtocolError.invalidNonceLength(nonce.count)
    }
    guard payload.count <= maxPayloadLength else {
      throw ProtocolError.payloadTooLong(payload.count)
    }

    let body = buildHeaderAndPayload(
      version: version,
      opcode: opcode,
      counter: counter,
      payload: payload
    )
    var macInput = Data(capacity: nonceLength + body.count)
    macInput.append(nonce)
    macInput.append(body)

    let tag = try computeTruncatedHMAC(psk: psk, macInput: macInput)
    var frame = Data(capacity: body.count + hmacTruncatedLength)
    frame.append(body)
    frame.append(tag)
    return frame
  }

  /// Verifies framing, version, and constant-time truncated HMAC-SHA256 of an encoded command
  /// frame.
  static func verifyCommandFrame(
    _ frame: Data,
    nonce: Data,
    psk: Data
  ) throws -> DecodedCommandFrame {
    guard psk.count == pskLength else {
      throw ProtocolError.invalidPSKLength(psk.count)
    }
    guard nonce.count == nonceLength else {
      throw ProtocolError.invalidNonceLength(nonce.count)
    }
    let bytes = Array(frame)
    guard bytes.count >= minCommandFrameLength, bytes.count <= maxCommandFrameLength else {
      throw ProtocolError.invalidFrameLength(expected: minCommandFrameLength, actual: bytes.count)
    }
    let payloadLen = Int(bytes[6])
    guard payloadLen <= maxPayloadLength else {
      throw ProtocolError.payloadTooLong(payloadLen)
    }
    let expectedLen = headerLength + payloadLen + hmacTruncatedLength
    guard bytes.count == expectedLen else {
      throw ProtocolError.invalidFrameLength(expected: expectedLen, actual: bytes.count)
    }
    let frameVersion = bytes[0]
    guard frameVersion == Self.version else {
      throw ProtocolError.unsupportedVersion(frameVersion)
    }

    let bodyEnd = headerLength + payloadLen
    var macInput = Data(capacity: nonceLength + bodyEnd)
    macInput.append(nonce)
    macInput.append(contentsOf: bytes[0..<bodyEnd])
    let expectedTag = try computeTruncatedHMAC(psk: psk, macInput: macInput)
    let actualTag = Data(bytes[bodyEnd..<bytes.count])
    guard constantTimeEqual(expectedTag, actualTag) else {
      throw ProtocolError.invalidMAC
    }

    guard let opcode = CommandOpcode(rawValue: bytes[1]) else {
      throw ProtocolError.unknownOpcode(bytes[1])
    }
    let counter = readUInt32LE(bytes, at: 2)
    let payload = Data(bytes[headerLength..<bodyEnd])
    return DecodedCommandFrame(
      version: frameVersion,
      opcode: opcode,
      counter: counter,
      payload: payload,
      hmacTruncated: actualTag
    )
  }

  /// Constant-time byte comparison for equal-length authentication tags.
  static func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
    guard lhs.count == rhs.count else { return false }
    var diff: UInt8 = 0
    for (a, b) in zip(lhs, rhs) {
      diff |= a ^ b
    }
    return diff == 0
  }

  private static func buildHeaderAndPayload(
    version: UInt8,
    opcode: UInt8,
    counter: UInt32,
    payload: Data
  ) -> Data {
    var body = Data(capacity: headerLength + payload.count)
    body.append(version)
    body.append(opcode)
    appendUInt32LE(counter, to: &body)
    body.append(UInt8(payload.count))
    body.append(payload)
    return body
  }

  static func appendUInt16LE(_ value: UInt16, to data: inout Data) {
    data.append(UInt8(truncatingIfNeeded: value))
    data.append(UInt8(truncatingIfNeeded: value >> 8))
  }

  static func appendUInt32LE(_ value: UInt32, to data: inout Data) {
    data.append(UInt8(truncatingIfNeeded: value))
    data.append(UInt8(truncatingIfNeeded: value >> 8))
    data.append(UInt8(truncatingIfNeeded: value >> 16))
    data.append(UInt8(truncatingIfNeeded: value >> 24))
  }

  static func readUInt16LE(_ bytes: [UInt8], at offset: Int) -> UInt16 {
    UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
  }

  static func readUInt32LE(_ bytes: [UInt8], at offset: Int) -> UInt32 {
    UInt32(bytes[offset])
      | (UInt32(bytes[offset + 1]) << 8)
      | (UInt32(bytes[offset + 2]) << 16)
      | (UInt32(bytes[offset + 3]) << 24)
  }
}

/// Errors produced when encoding or decoding PacificaKey BLE frames.
enum ProtocolError: Error, Equatable, LocalizedError {
  case invalidFrameLength(expected: Int, actual: Int)
  case unsupportedVersion(UInt8)
  case invalidPSKLength(Int)
  case invalidNonceLength(Int)
  case payloadTooLong(Int)
  case invalidMAC
  case unknownOpcode(UInt8)
  case driveTimeoutOutOfRange(UInt16)
  case lvdOutOfRange(UInt16)

  var errorDescription: String? {
    switch self {
    case .invalidFrameLength(let expected, let actual):
      return "Invalid BLE packet length (expected \(expected) bytes, got \(actual))."
    case .unsupportedVersion(let version):
      return "Unsupported protocol version \(version)."
    case .invalidPSKLength(let count):
      return "PSK must be 32 bytes (got \(count))."
    case .invalidNonceLength(let count):
      return "Challenge nonce must be 8 bytes (got \(count))."
    case .payloadTooLong(let count):
      return "Command payload exceeds 16 bytes (got \(count))."
    case .invalidMAC:
      return "Command HMAC-SHA256 verification failed."
    case .unknownOpcode(let raw):
      return String(format: "Unknown command opcode 0x%02X.", raw)
    case .driveTimeoutOutOfRange(let seconds):
      return "Drive timeout \(seconds) s is outside allowed range 30–7200 s."
    case .lvdOutOfRange(let mv):
      return "LVD threshold \(mv) mV is outside allowed range 10500–13000 mV."
    }
  }
}

/// All 9 command opcodes defined in `protocol/PROTOCOL.md` §4.
enum CommandOpcode: UInt8, CaseIterable, Equatable, Sendable {
  case unlock = 0x01
  case lock = 0x02
  case leftSlide = 0x03
  case rightSlide = 0x04
  case liftgate = 0x05
  case remoteStart = 0x06
  case fobPower = 0x07
  case setConfig = 0x08
  case ping = 0x09

  var wireName: String {
    switch self {
    case .unlock: return "UNLOCK"
    case .lock: return "LOCK"
    case .leftSlide: return "LEFT_SLIDE"
    case .rightSlide: return "RIGHT_SLIDE"
    case .liftgate: return "LIFTGATE"
    case .remoteStart: return "REMOTE_START"
    case .fobPower: return "FOB_POWER"
    case .setConfig: return "SET_CONFIG"
    case .ping: return "PING"
    }
  }
}

/// Typed, payload-validated command sent to the `PacificaKey` module.
enum PacificaCommand: Equatable, Sendable {
  case unlock
  case lock
  case leftSlide
  case rightSlide
  case liftgate
  case remoteStart
  case fobPower(enabled: Bool)
  case setConfig(driveTimeoutSeconds: UInt16, lvdMillivolts: UInt16)
  case ping

  var opcode: CommandOpcode {
    switch self {
    case .unlock: return .unlock
    case .lock: return .lock
    case .leftSlide: return .leftSlide
    case .rightSlide: return .rightSlide
    case .liftgate: return .liftgate
    case .remoteStart: return .remoteStart
    case .fobPower: return .fobPower
    case .setConfig: return .setConfig
    case .ping: return .ping
    }
  }

  var displayName: String {
    switch self {
    case .unlock: return "Unlock"
    case .lock: return "Lock"
    case .leftSlide: return "Left Slide"
    case .rightSlide: return "Right Slide"
    case .liftgate: return "Liftgate"
    case .remoteStart: return "Remote Start"
    case .fobPower(let enabled): return enabled ? "Drive Mode On" : "Drive Mode Off"
    case .setConfig: return "Save Config"
    case .ping: return "Ping"
    }
  }

  /// Whether firmware blocks this command during an active 12 V LVD lockout. Per
  /// `protocol/PROTOCOL.md` §4, `FOB_POWER(0)`, `SET_CONFIG`, and `PING` remain accepted during LVD
  /// lockout.
  var isBlockedByLVD: Bool {
    switch self {
    case .unlock, .lock, .leftSlide, .rightSlide, .liftgate, .remoteStart:
      return true
    case .fobPower(let enabled):
      return enabled
    case .setConfig, .ping:
      return false
    }
  }

  func encodedPayload() throws -> Data {
    switch self {
    case .unlock, .lock, .leftSlide, .rightSlide, .liftgate, .remoteStart, .ping:
      return Data()
    case .fobPower(let enabled):
      return Data([enabled ? 0x01 : 0x00])
    case .setConfig(let driveTimeoutSeconds, let lvdMillivolts):
      guard PacificaProtocol.driveTimeoutSecondsRange.contains(driveTimeoutSeconds) else {
        throw ProtocolError.driveTimeoutOutOfRange(driveTimeoutSeconds)
      }
      guard PacificaProtocol.lvdMillivoltsRange.contains(lvdMillivolts) else {
        throw ProtocolError.lvdOutOfRange(lvdMillivolts)
      }
      var payload = Data(capacity: 4)
      PacificaProtocol.appendUInt16LE(driveTimeoutSeconds, to: &payload)
      PacificaProtocol.appendUInt16LE(lvdMillivolts, to: &payload)
      return payload
    }
  }
}

/// Verified command frame returned by `PacificaProtocol.verifyCommandFrame`.
struct DecodedCommandFrame: Equatable, Sendable {
  let version: UInt8
  let opcode: CommandOpcode
  let counter: UInt32
  let payload: Data
  let hmacTruncated: Data
}

/// Bitmask for `StatusFrame.flags` (`protocol/PROTOCOL.md` §3.2). Bits `4..7` are reserved and
/// ignored when decoding.
struct StatusFlags: OptionSet, Equatable, Sendable {
  let rawValue: UInt8

  static let fobPower = StatusFlags(rawValue: 1 << 0)
  static let lvd = StatusFlags(rawValue: 1 << 1)
  static let driveActive = StatusFlags(rawValue: 1 << 2)
  static let busy = StatusFlags(rawValue: 1 << 3)
  static let knownMask: UInt8 = 0x0F
}

/// Result code reported in `StatusFrame.lastStatus` (`protocol/PROTOCOL.md` §6).
enum CommandStatus: Equatable, Sendable {
  case ok
  case malformed
  case badVersion
  case badMAC
  case replay
  case unknownOpcode
  case invalidPayload
  case busy
  case lvdLockout
  case unprovisioned
  case internalError
  case unknown(UInt8)

  init(rawValue: UInt8) {
    switch rawValue {
    case 0x00: self = .ok
    case 0x01: self = .malformed
    case 0x02: self = .badVersion
    case 0x03: self = .badMAC
    case 0x04: self = .replay
    case 0x05: self = .unknownOpcode
    case 0x06: self = .invalidPayload
    case 0x07: self = .busy
    case 0x08: self = .lvdLockout
    case 0x09: self = .unprovisioned
    case 0x0A: self = .internalError
    default: self = .unknown(rawValue)
    }
  }

  var rawValue: UInt8 {
    switch self {
    case .ok: return 0x00
    case .malformed: return 0x01
    case .badVersion: return 0x02
    case .badMAC: return 0x03
    case .replay: return 0x04
    case .unknownOpcode: return 0x05
    case .invalidPayload: return 0x06
    case .busy: return 0x07
    case .lvdLockout: return 0x08
    case .unprovisioned: return 0x09
    case .internalError: return 0x0A
    case .unknown(let code): return code
    }
  }

  /// Whether the client should re-read `Challenge` and retry once (§5.3).
  var shouldRetryWithFreshChallenge: Bool {
    self == .badMAC || self == .replay
  }

  var message: String {
    switch self {
    case .ok: return "OK"
    case .malformed: return "Malformed command packet."
    case .badVersion: return "Firmware rejected protocol version."
    case .badMAC: return "Authentication failed. Check your 32-byte PSK."
    case .replay: return "Stale command counter rejected by firmware."
    case .unknownOpcode: return "Firmware does not recognize this command."
    case .invalidPayload: return "Invalid command parameter or out-of-range setting."
    case .busy: return "Fob is busy finishing another button press."
    case .lvdLockout: return "Blocked by 12V low-voltage battery lockout."
    case .unprovisioned: return "Firmware has no PSK provisioned yet."
    case .internalError: return "Firmware internal fault (TRNG unavailable)."
    case .unknown(let code): return String(format: "Unknown firmware status (0x%02X).", code)
    }
  }
}

/// Decoded 16-byte little-endian Status characteristic (`7C4A0003`).
struct StatusFrame: Equatable, Sendable {
  let version: UInt8
  let flags: StatusFlags
  let vbatMillivolts: UInt16
  let fobRemainingSeconds: UInt16
  let lastStatus: CommandStatus
  let lastRSSIRaw: Int8
  let uptimeSeconds: UInt32
  let firmwareMajor: UInt8
  let firmwareMinor: UInt8
  let firmwarePatch: UInt16

  var isFobPowered: Bool { flags.contains(.fobPower) }
  var isLVDActive: Bool { flags.contains(.lvd) }
  var isDriveActive: Bool { flags.contains(.driveActive) }
  var isBusy: Bool { flags.contains(.busy) }

  /// `nil` before the firmware captures its first ADC sample (`vbat_mv == 0`).
  var batteryVolts: Double? {
    vbatMillivolts == 0 ? nil : Double(vbatMillivolts) / 1000.0
  }

  /// `nil` when firmware sends the `127` (`0x7F`) unavailable sentinel.
  var lastRSSIDbm: Int? {
    lastRSSIRaw == PacificaProtocol.unavailableRSSI ? nil : Int(lastRSSIRaw)
  }

  var firmwareVersionString: String {
    "\(firmwareMajor).\(firmwareMinor).\(firmwarePatch)"
  }

  /// Decodes an exact 16-byte Status frame, ignoring reserved flag bits `4..7`.
  static func decode(_ data: Data) throws -> StatusFrame {
    let bytes = Array(data)
    guard bytes.count == PacificaProtocol.statusFrameLength else {
      throw ProtocolError.invalidFrameLength(
        expected: PacificaProtocol.statusFrameLength,
        actual: bytes.count
      )
    }
    let version = bytes[0]
    guard version == PacificaProtocol.version else {
      throw ProtocolError.unsupportedVersion(version)
    }
    return StatusFrame(
      version: version,
      flags: StatusFlags(rawValue: bytes[1] & StatusFlags.knownMask),
      vbatMillivolts: PacificaProtocol.readUInt16LE(bytes, at: 2),
      fobRemainingSeconds: PacificaProtocol.readUInt16LE(bytes, at: 4),
      lastStatus: CommandStatus(rawValue: bytes[6]),
      lastRSSIRaw: Int8(bitPattern: bytes[7]),
      uptimeSeconds: PacificaProtocol.readUInt32LE(bytes, at: 8),
      firmwareMajor: bytes[12],
      firmwareMinor: bytes[13],
      firmwarePatch: PacificaProtocol.readUInt16LE(bytes, at: 14)
    )
  }

  /// Encodes back into the exact 16-byte little-endian wire layout.
  func encode() -> Data {
    var data = Data(capacity: PacificaProtocol.statusFrameLength)
    data.append(version)
    data.append(flags.rawValue & StatusFlags.knownMask)
    PacificaProtocol.appendUInt16LE(vbatMillivolts, to: &data)
    PacificaProtocol.appendUInt16LE(fobRemainingSeconds, to: &data)
    data.append(lastStatus.rawValue)
    data.append(UInt8(bitPattern: lastRSSIRaw))
    PacificaProtocol.appendUInt32LE(uptimeSeconds, to: &data)
    data.append(firmwareMajor)
    data.append(firmwareMinor)
    PacificaProtocol.appendUInt16LE(firmwarePatch, to: &data)
    return data
  }
}

/// Decoded 12-byte little-endian Challenge characteristic (`7C4A0004`).
struct ChallengeFrame: Equatable, Sendable {
  let nonce: Data
  let minCounter: UInt32

  static func decode(_ data: Data) throws -> ChallengeFrame {
    let bytes = Array(data)
    guard bytes.count == PacificaProtocol.challengeFrameLength else {
      throw ProtocolError.invalidFrameLength(
        expected: PacificaProtocol.challengeFrameLength,
        actual: bytes.count
      )
    }
    return ChallengeFrame(
      nonce: Data(bytes[0..<PacificaProtocol.nonceLength]),
      minCounter: PacificaProtocol.readUInt32LE(bytes, at: PacificaProtocol.nonceLength)
    )
  }

  func encode() -> Data {
    var data = Data(capacity: PacificaProtocol.challengeFrameLength)
    data.append(nonce)
    PacificaProtocol.appendUInt32LE(minCounter, to: &data)
    return data
  }
}

/// Battery health classification for the dashboard 12V pill.
enum BatteryHealth: Equatable, Sendable {
  case unknown
  case healthy
  case warning
  case critical

  static func classify(
    vbatMillivolts: UInt16,
    isLVDActive: Bool,
    lvdThresholdMillivolts: UInt16 = PacificaProtocol.defaultLVDMillivolts
  ) -> BatteryHealth {
    if isLVDActive {
      return .critical
    }
    guard vbatMillivolts > 0 else {
      return .unknown
    }
    if vbatMillivolts < lvdThresholdMillivolts {
      return .critical
    }
    let warningCutoff = lvdThresholdMillivolts.addingReportingOverflow(
      PacificaProtocol.lvdHysteresisMillivolts
    )
    let amberMax = warningCutoff.overflow ? UInt16.max : warningCutoff.partialValue
    if vbatMillivolts <= amberMax {
      return .warning
    }
    return .healthy
  }
}
