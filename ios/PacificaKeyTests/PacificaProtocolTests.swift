import CryptoKit
import XCTest

@testable import PacificaKey

final class PacificaProtocolTests: XCTestCase {
  // MARK: - Golden Vector JSON Schema (protocol/test_vectors.json)

  private struct VectorFile: Decodable {
    let protocolVersion: UInt8
    let deviceName: String
    let uuids: UUIDSet
    let commandVectors: [CommandVector]
    let statusVectors: [StatusVector]
    let challengeVectors: [ChallengeVector]

    enum CodingKeys: String, CodingKey {
      case protocolVersion = "protocol_version"
      case deviceName = "device_name"
      case uuids
      case commandVectors = "command_vectors"
      case statusVectors = "status_vectors"
      case challengeVectors = "challenge_vectors"
    }
  }

  private struct UUIDSet: Decodable {
    let service: String
    let command: String
    let status: String
    let challenge: String
  }

  private struct CommandVector: Decodable {
    let name: String
    let pskHex: String
    let nonceHex: String
    let version: UInt8
    let opcode: UInt8
    let opcodeName: String
    let counter: UInt32
    let payloadHex: String
    let macInputHex: String
    let hmacFullHex: String
    let hmacTruncHex: String
    let frameHex: String
    let frameLen: Int

    enum CodingKeys: String, CodingKey {
      case name
      case pskHex = "psk_hex"
      case nonceHex = "nonce_hex"
      case version
      case opcode
      case opcodeName = "opcode_name"
      case counter
      case payloadHex = "payload_hex"
      case macInputHex = "mac_input_hex"
      case hmacFullHex = "hmac_full_hex"
      case hmacTruncHex = "hmac_trunc_hex"
      case frameHex = "frame_hex"
      case frameLen = "frame_len"
    }
  }

  private struct StatusVector: Decodable {
    let name: String
    let version: UInt8
    let flags: UInt8
    let fobPwr: Bool
    let lvd: Bool
    let driveActive: Bool
    let busy: Bool
    let vbatMv: UInt16
    let fobRemS: UInt16
    let lastStatus: UInt8
    let lastRssi: Int8
    let uptimeS: UInt32
    let fwMajor: UInt8
    let fwMinor: UInt8
    let fwPatch: UInt16
    let frameHex: String

    enum CodingKeys: String, CodingKey {
      case name
      case version
      case flags
      case fobPwr = "fob_pwr"
      case lvd
      case driveActive = "drive_active"
      case busy
      case vbatMv = "vbat_mv"
      case fobRemS = "fob_rem_s"
      case lastStatus = "last_status"
      case lastRssi = "last_rssi"
      case uptimeS = "uptime_s"
      case fwMajor = "fw_major"
      case fwMinor = "fw_minor"
      case fwPatch = "fw_patch"
      case frameHex = "frame_hex"
    }
  }

  private struct ChallengeVector: Decodable {
    let name: String
    let nonceHex: String
    let minCounter: UInt32
    let frameHex: String

    enum CodingKeys: String, CodingKey {
      case name
      case nonceHex = "nonce_hex"
      case minCounter = "min_counter"
      case frameHex = "frame_hex"
    }
  }

  private func loadGoldenVectors() throws -> VectorFile {
    let bundle = Bundle(for: Self.self)
    let url = try XCTUnwrap(
      bundle.url(forResource: "test_vectors", withExtension: "json"),
      "Missing bundled protocol/test_vectors.json resource"
    )
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode(VectorFile.self, from: data)
  }

  private func hex(_ string: String) throws -> Data {
    try XCTUnwrap(PSKParser.decodeStrictHex(string), "Invalid hex literal: \(string)")
  }

  // MARK: - Golden Vector Parity

  func testMetadataAndUUIDsMatchGoldenSpec() throws {
    let spec = try loadGoldenVectors()
    XCTAssertEqual(PacificaProtocol.version, spec.protocolVersion)
    XCTAssertEqual(PacificaProtocol.deviceName, spec.deviceName)
    XCTAssertEqual(PacificaProtocol.serviceUUIDString, spec.uuids.service)
    XCTAssertEqual(PacificaProtocol.commandUUIDString, spec.uuids.command)
    XCTAssertEqual(PacificaProtocol.statusUUIDString, spec.uuids.status)
    XCTAssertEqual(PacificaProtocol.challengeUUIDString, spec.uuids.challenge)
  }

  func testAllGoldenCommandVectors() throws {
    let spec = try loadGoldenVectors()
    XCTAssertGreaterThanOrEqual(spec.commandVectors.count, 3)

    for vector in spec.commandVectors {
      let psk = try hex(vector.pskHex)
      let nonce = try hex(vector.nonceHex)
      let payload = try hex(vector.payloadHex)

      let opcode = try XCTUnwrap(CommandOpcode(rawValue: vector.opcode), vector.name)
      XCTAssertEqual(opcode.wireName, vector.opcodeName, vector.name)

      let macInput = try PacificaProtocol.buildMACInput(
        nonce: nonce,
        version: vector.version,
        opcode: vector.opcode,
        counter: vector.counter,
        payload: payload
      )
      XCTAssertEqual(PSKParser.encodeHex(macInput), vector.macInputHex, vector.name)

      let fullMAC = Data(
        HMAC<SHA256>.authenticationCode(for: macInput, using: SymmetricKey(data: psk))
      )
      XCTAssertEqual(PSKParser.encodeHex(fullMAC), vector.hmacFullHex, vector.name)

      let truncMAC = try PacificaProtocol.computeTruncatedHMAC(psk: psk, macInput: macInput)
      XCTAssertEqual(PSKParser.encodeHex(truncMAC), vector.hmacTruncHex, vector.name)

      let frame = try PacificaProtocol.encodeRawCommand(
        version: vector.version,
        opcode: vector.opcode,
        counter: vector.counter,
        payload: payload,
        nonce: nonce,
        psk: psk
      )
      XCTAssertEqual(frame.count, vector.frameLen, vector.name)
      XCTAssertEqual(PSKParser.encodeHex(frame), vector.frameHex, vector.name)

      let decoded = try PacificaProtocol.verifyCommandFrame(frame, nonce: nonce, psk: psk)
      XCTAssertEqual(decoded.version, vector.version, vector.name)
      XCTAssertEqual(decoded.opcode, opcode, vector.name)
      XCTAssertEqual(decoded.counter, vector.counter, vector.name)
      XCTAssertEqual(decoded.payload, payload, vector.name)
      XCTAssertEqual(PSKParser.encodeHex(decoded.hmacTruncated), vector.hmacTruncHex, vector.name)
    }
  }

  func testTypedCommandsMatchGoldenFrames() throws {
    let spec = try loadGoldenVectors()
    let byName = Dictionary(uniqueKeysWithValues: spec.commandVectors.map { ($0.name, $0) })

    let v1 = try XCTUnwrap(byName["v1_unlock_empty_payload"])
    let f1 = try PacificaProtocol.encodeCommand(
      .unlock,
      counter: v1.counter,
      nonce: hex(v1.nonceHex),
      psk: hex(v1.pskHex)
    )
    XCTAssertEqual(PSKParser.encodeHex(f1), v1.frameHex)

    let v2 = try XCTUnwrap(byName["v2_fob_power_on_1b_payload"])
    let f2 = try PacificaProtocol.encodeCommand(
      .fobPower(enabled: true),
      counter: v2.counter,
      nonce: hex(v2.nonceHex),
      psk: hex(v2.pskHex)
    )
    XCTAssertEqual(PSKParser.encodeHex(f2), v2.frameHex)

    let v3 = try XCTUnwrap(byName["v3_set_config_4b_payload"])
    let f3 = try PacificaProtocol.encodeCommand(
      .setConfig(driveTimeoutSeconds: 1200, lvdMillivolts: 11_800),
      counter: v3.counter,
      nonce: hex(v3.nonceHex),
      psk: hex(v3.pskHex)
    )
    XCTAssertEqual(PSKParser.encodeHex(f3), v3.frameHex)
  }

  func testAllGoldenStatusVectors() throws {
    let spec = try loadGoldenVectors()
    XCTAssertGreaterThanOrEqual(spec.statusVectors.count, 2)

    for vector in spec.statusVectors {
      let raw = try hex(vector.frameHex)
      let status = try StatusFrame.decode(raw)
      XCTAssertEqual(status.version, vector.version, vector.name)
      XCTAssertEqual(status.flags.rawValue, vector.flags, vector.name)
      XCTAssertEqual(status.isFobPowered, vector.fobPwr, vector.name)
      XCTAssertEqual(status.isLVDActive, vector.lvd, vector.name)
      XCTAssertEqual(status.isDriveActive, vector.driveActive, vector.name)
      XCTAssertEqual(status.isBusy, vector.busy, vector.name)
      XCTAssertEqual(status.vbatMillivolts, vector.vbatMv, vector.name)
      XCTAssertEqual(status.fobRemainingSeconds, vector.fobRemS, vector.name)
      XCTAssertEqual(status.lastStatus.rawValue, vector.lastStatus, vector.name)
      XCTAssertEqual(status.lastRSSIRaw, vector.lastRssi, vector.name)
      XCTAssertEqual(
        status.lastRSSIDbm,
        vector.lastRssi == PacificaProtocol.unavailableRSSI ? nil : Int(vector.lastRssi),
        vector.name
      )
      XCTAssertEqual(status.uptimeSeconds, vector.uptimeS, vector.name)
      XCTAssertEqual(status.firmwareMajor, vector.fwMajor, vector.name)
      XCTAssertEqual(status.firmwareMinor, vector.fwMinor, vector.name)
      XCTAssertEqual(status.firmwarePatch, vector.fwPatch, vector.name)
      XCTAssertEqual(status.encode(), raw, vector.name)
    }
  }

  func testAllGoldenChallengeVectors() throws {
    let spec = try loadGoldenVectors()
    XCTAssertGreaterThanOrEqual(spec.challengeVectors.count, 2)

    for vector in spec.challengeVectors {
      let raw = try hex(vector.frameHex)
      let challenge = try ChallengeFrame.decode(raw)
      XCTAssertEqual(PSKParser.encodeHex(challenge.nonce), vector.nonceHex, vector.name)
      XCTAssertEqual(challenge.minCounter, vector.minCounter, vector.name)
      XCTAssertEqual(challenge.encode(), raw, vector.name)
    }
  }

  // MARK: - Opcodes, Config Bounds & Tamper Rejection

  func testAllNineOpcodesAndLVDRules() throws {
    XCTAssertEqual(CommandOpcode.allCases.map(\.rawValue), Array(UInt8(0x01)...UInt8(0x09)))

    let cases: [(PacificaCommand, UInt8, [UInt8], Bool)] = [
      (.unlock, 0x01, [], true),
      (.lock, 0x02, [], true),
      (.leftSlide, 0x03, [], true),
      (.rightSlide, 0x04, [], true),
      (.liftgate, 0x05, [], true),
      (.remoteStart, 0x06, [], true),
      (.fobPower(enabled: false), 0x07, [0x00], false),
      (.fobPower(enabled: true), 0x07, [0x01], true),
      (
        .setConfig(driveTimeoutSeconds: 30, lvdMillivolts: 10_500), 0x08, [0x1E, 0x00, 0x04, 0x29],
        false
      ),
      (
        .setConfig(driveTimeoutSeconds: 7200, lvdMillivolts: 13_000), 0x08,
        [0x20, 0x1C, 0xC8, 0x32], false
      ),
      (.ping, 0x09, [], false),
    ]

    for (cmd, expectedOpcode, expectedPayload, blockedByLVD) in cases {
      XCTAssertEqual(cmd.opcode.rawValue, expectedOpcode)
      XCTAssertEqual(Array(try cmd.encodedPayload()), expectedPayload)
      XCTAssertEqual(cmd.isBlockedByLVD, blockedByLVD)
    }
  }

  func testSetConfigRejectsOutOfRangeValues() {
    XCTAssertThrowsError(
      try PacificaCommand.setConfig(driveTimeoutSeconds: 29, lvdMillivolts: 11_800).encodedPayload()
    ) { XCTAssertEqual($0 as? ProtocolError, .driveTimeoutOutOfRange(29)) }

    XCTAssertThrowsError(
      try PacificaCommand.setConfig(driveTimeoutSeconds: 7201, lvdMillivolts: 11_800)
        .encodedPayload()
    ) { XCTAssertEqual($0 as? ProtocolError, .driveTimeoutOutOfRange(7201)) }

    XCTAssertThrowsError(
      try PacificaCommand.setConfig(driveTimeoutSeconds: 900, lvdMillivolts: 10_499)
        .encodedPayload()
    ) { XCTAssertEqual($0 as? ProtocolError, .lvdOutOfRange(10_499)) }

    XCTAssertThrowsError(
      try PacificaCommand.setConfig(driveTimeoutSeconds: 900, lvdMillivolts: 13_001)
        .encodedPayload()
    ) { XCTAssertEqual($0 as? ProtocolError, .lvdOutOfRange(13_001)) }
  }

  func testCommandFramingLimitsAndTamperDetection() throws {
    let psk = Data(0..<32)
    let nonce = Data([1, 2, 3, 4, 5, 6, 7, 8])

    // Maximum 16-byte payload produces a 39-byte frame.
    let maxFrame = try PacificaProtocol.encodeRawCommand(
      opcode: CommandOpcode.ping.rawValue,
      counter: UInt32.max,
      payload: Data(repeating: 0xAB, count: 16),
      nonce: nonce,
      psk: psk
    )
    XCTAssertEqual(maxFrame.count, 39)
    let verified = try PacificaProtocol.verifyCommandFrame(maxFrame, nonce: nonce, psk: psk)
    XCTAssertEqual(verified.counter, UInt32.max)

    // 17-byte payload, wrong PSK length, wrong nonce length, wrong version.
    XCTAssertThrowsError(
      try PacificaProtocol.encodeRawCommand(
        opcode: 0x09,
        counter: 1,
        payload: Data(repeating: 0, count: 17),
        nonce: nonce,
        psk: psk
      )
    ) { XCTAssertEqual($0 as? ProtocolError, .payloadTooLong(17)) }

    XCTAssertThrowsError(
      try PacificaProtocol.encodeCommand(.ping, counter: 1, nonce: nonce, psk: Data(count: 31))
    ) { XCTAssertEqual($0 as? ProtocolError, .invalidPSKLength(31)) }

    XCTAssertThrowsError(
      try PacificaProtocol.encodeCommand(.ping, counter: 1, nonce: Data(count: 7), psk: psk)
    ) { XCTAssertEqual($0 as? ProtocolError, .invalidNonceLength(7)) }

    // Flipping a single bit in the MAC or changing the nonce must fail verification.
    var tampered = maxFrame
    tampered[tampered.count - 1] ^= 0x01
    XCTAssertThrowsError(
      try PacificaProtocol.verifyCommandFrame(tampered, nonce: nonce, psk: psk)
    ) { XCTAssertEqual($0 as? ProtocolError, .invalidMAC) }

    var wrongNonce = nonce
    wrongNonce[0] ^= 0x80
    XCTAssertThrowsError(
      try PacificaProtocol.verifyCommandFrame(maxFrame, nonce: wrongNonce, psk: psk)
    ) { XCTAssertEqual($0 as? ProtocolError, .invalidMAC) }

    // Short command frame.
    XCTAssertThrowsError(
      try PacificaProtocol.verifyCommandFrame(Data(count: 22), nonce: nonce, psk: psk)
    ) { XCTAssertEqual($0 as? ProtocolError, .invalidFrameLength(expected: 23, actual: 22)) }
  }

  // MARK: - Status & Challenge Edge Cases

  func testStatusEdgeCasesAndMalformedPackets() throws {
    // vbat_mv = 11799 (0x2E17), LVD flag + reserved upper bits 0xF0 set, RSSI = -95 (0xA1).
    let raw = Data([
      0x01, 0xF2, 0x17, 0x2E, 0x00, 0x00, 0x08, 0xA1,
      0x80, 0x51, 0x01, 0x00, 0x01, 0x02, 0x2C, 0x01,
    ])
    // Decode from a non-zero-based Data slice to ensure no startIndex bug.
    let padded = Data([0xFF, 0xEE]) + raw + Data([0xDD])
    let slice = padded[2..<18]
    let status = try StatusFrame.decode(slice)
    XCTAssertEqual(status.flags, [.lvd])
    XCTAssertTrue(status.isLVDActive)
    XCTAssertFalse(status.isFobPowered)
    XCTAssertEqual(status.vbatMillivolts, 11_799)
    XCTAssertEqual(status.batteryVolts ?? 0, 11.799, accuracy: 0.0001)
    XCTAssertEqual(status.lastStatus, .lvdLockout)
    XCTAssertEqual(status.lastRSSIRaw, -95)
    XCTAssertEqual(status.lastRSSIDbm, -95)
    XCTAssertEqual(status.firmwareVersionString, "1.2.300")

    // vbat_mv = 0 (before first sample) and RSSI = 127 (0x7F, unavailable sentinel).
    let initial = Data([
      0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x7F,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
    ])
    let decodedInitial = try StatusFrame.decode(initial)
    XCTAssertNil(decodedInitial.batteryVolts)
    XCTAssertEqual(decodedInitial.lastRSSIRaw, 127)
    XCTAssertNil(decodedInitial.lastRSSIDbm)

    // Most negative Int8 RSSI (-128 = 0x80).
    var minRSSI = initial
    minRSSI[7] = 0x80
    XCTAssertEqual(try StatusFrame.decode(minRSSI).lastRSSIRaw, -128)

    // Empty, short, and overlong packets.
    for badLen in [0, 1, 15, 17, 32] {
      XCTAssertThrowsError(try StatusFrame.decode(Data(count: badLen))) {
        XCTAssertEqual($0 as? ProtocolError, .invalidFrameLength(expected: 16, actual: badLen))
      }
    }

    // Unsupported version.
    var badVersion = initial
    badVersion[0] = 2
    XCTAssertThrowsError(try StatusFrame.decode(badVersion)) {
      XCTAssertEqual($0 as? ProtocolError, .unsupportedVersion(2))
    }
  }

  func testChallengeMalformedPacketsAndSliceDecoding() throws {
    for badLen in [0, 8, 11, 13, 20] {
      XCTAssertThrowsError(try ChallengeFrame.decode(Data(count: badLen))) {
        XCTAssertEqual($0 as? ProtocolError, .invalidFrameLength(expected: 12, actual: badLen))
      }
    }

    let padded = Data([0x99]) + Data([0, 1, 2, 3, 4, 5, 6, 7, 0xFF, 0xFF, 0xFF, 0xFF])
    let challenge = try ChallengeFrame.decode(padded[1..<13])
    XCTAssertEqual(challenge.nonce, Data([0, 1, 2, 3, 4, 5, 6, 7]))
    XCTAssertEqual(challenge.minCounter, UInt32.max)
  }

  func testAllCommandStatusCodesAndRetryPolicy() {
    let expected: [(UInt8, CommandStatus, Bool)] = [
      (0x00, .ok, false),
      (0x01, .malformed, false),
      (0x02, .badVersion, false),
      (0x03, .badMAC, true),
      (0x04, .replay, true),
      (0x05, .unknownOpcode, false),
      (0x06, .invalidPayload, false),
      (0x07, .busy, false),
      (0x08, .lvdLockout, false),
      (0x09, .unprovisioned, false),
      (0x0A, .internalError, false),
      (0xFE, .unknown(0xFE), false),
    ]
    for (raw, status, shouldRetry) in expected {
      let decoded = CommandStatus(rawValue: raw)
      XCTAssertEqual(decoded, status)
      XCTAssertEqual(decoded.rawValue, raw)
      XCTAssertEqual(decoded.shouldRetryWithFreshChallenge, shouldRetry)
      XCTAssertFalse(decoded.message.isEmpty)
    }
  }

  func testBatteryHealthClassification() {
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 0, isLVDActive: false), .unknown)
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 0, isLVDActive: true), .critical)
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 12_600, isLVDActive: true), .critical)
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 11_799, isLVDActive: false), .critical)
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 11_800, isLVDActive: false), .warning)
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 12_100, isLVDActive: false), .warning)
    XCTAssertEqual(BatteryHealth.classify(vbatMillivolts: 12_101, isLVDActive: false), .healthy)
  }

  // MARK: - PSK Parsing & Keychain Validation

  func testPSKParserAcceptsHexAndCanonicalQRURI() throws {
    let rawHex = "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"
    let expected = Data(0..<32)

    XCTAssertEqual(try PSKParser.parse(rawHex), expected)
    XCTAssertEqual(try PSKParser.parse("  0x\(rawHex.uppercased())\n"), expected)
    XCTAssertEqual(try PSKParser.parse("pacificakey://psk?v=1&key=\(rawHex)"), expected)

    let grouped = stride(from: 0, to: rawHex.count, by: 2).map { offset -> String in
      let start = rawHex.index(rawHex.startIndex, offsetBy: offset)
      let end = rawHex.index(start, offsetBy: 2)
      return String(rawHex[start..<end])
    }.joined(separator: ":")
    XCTAssertEqual(try PSKParser.parse(grouped), expected)

    XCTAssertThrowsError(try PSKParser.parse("   ")) {
      XCTAssertEqual($0 as? PSKParseError, .empty)
    }
    XCTAssertThrowsError(try PSKParser.parse("pacificakey://psk?v=2&key=\(rawHex)")) {
      XCTAssertEqual($0 as? PSKParseError, .unsupportedQRVersion("2"))
    }
    XCTAssertThrowsError(try PSKParser.parse("pacificakey://psk?v=1")) {
      XCTAssertEqual($0 as? PSKParseError, .empty)
    }
    XCTAssertThrowsError(try PSKParser.parse(String(repeating: "0", count: 64))) {
      XCTAssertEqual($0 as? PSKParseError, .allZeroKey)
    }
    XCTAssertThrowsError(try PSKParser.parse(String(repeating: "ab", count: 16))) {
      XCTAssertEqual($0 as? PSKParseError, .invalidLength(expectedBytes: 32, actualBytes: 16))
    }
    XCTAssertThrowsError(try PSKParser.parse(String(repeating: "z", count: 64))) {
      XCTAssertEqual($0 as? PSKParseError, .invalidHex)
    }

    // Invalid key length fails before touching Keychain.
    let store = KeychainPSKStore(service: "com.danielsuo.pacificakey.tests", account: "unit")
    XCTAssertThrowsError(try store.save(Data(count: 16))) {
      XCTAssertEqual($0 as? KeychainPSKError, .invalidKeyLength(16))
    }

    // Fingerprint is deterministic first 4 bytes of SHA-256(0x00..0x1f).
    XCTAssertEqual(KeychainPSKStore.fingerprint(of: expected), "63:0D:CD:29")
  }
}
