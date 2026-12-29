import Security
import XCTest

@testable import PacificaKey

final class WatchKeySyncTests: XCTestCase {
  private final class InMemoryPSKStore: PSKStoring {
    var stored: Data?
    var loadError: Error?
    var saveCount = 0
    var deleteCount = 0

    func load() throws -> Data? {
      if let loadError { throw loadError }
      return stored
    }

    func save(_ key: Data) throws {
      stored = key
      saveCount += 1
    }

    func delete() throws {
      stored = nil
      deleteCount += 1
    }
  }

  private var suiteName: String!
  private var defaults: UserDefaults!

  override func setUp() {
    super.setUp()
    suiteName = "com.danielsuo.pacificakey.tests.watchsync.\(UUID().uuidString)"
    defaults = UserDefaults(suiteName: suiteName)
  }

  override func tearDown() {
    defaults.removePersistentDomain(forName: suiteName)
    defaults = nil
    suiteName = nil
    super.tearDown()
  }

  private func sampleKey(seed: UInt8 = 1) -> Data {
    Data((0..<32).map { UInt8(($0 + Int(seed)) & 0xFF) })
  }

  private func assertDecodeError(
    _ payload: [String: Any],
    expected: WatchKeySyncError,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertThrowsError(try WatchKeySyncPayload.decode(payload), file: file, line: line) { error in
      XCTAssertEqual(error as? WatchKeySyncError, expected, file: file, line: line)
    }
  }

  func testEncodeDecodeValid32BytePSKRoundTripsThroughPropertyList() throws {
    let key = sampleKey(seed: 0x10)
    let timestamp = Date(timeIntervalSince1970: 1_767_000_000.25)
    let encoded = try WatchKeySyncPayload.encode(.setPSK(key), updatedAt: timestamp)

    XCTAssertTrue(PropertyListSerialization.propertyList(encoded, isValidFor: .binary))
    let serialized = try PropertyListSerialization.data(
      fromPropertyList: encoded,
      format: .binary,
      options: 0
    )
    let deserialized = try XCTUnwrap(
      PropertyListSerialization.propertyList(from: serialized, format: nil) as? [String: Any]
    )

    let decoded = try WatchKeySyncPayload.decode(deserialized)
    XCTAssertEqual(decoded.message, .setPSK(key))
    XCTAssertEqual(decoded.updatedAt, timestamp.timeIntervalSince1970, accuracy: 0.000_001)
  }

  func testEncodeDecodeDeleteMessageOmitsPSKBytes() throws {
    let timestamp = Date(timeIntervalSince1970: 1_767_000_010)
    let encoded = try WatchKeySyncPayload.encode(.deletePSK, updatedAt: timestamp)

    XCTAssertNil(encoded[WatchKeySyncPayload.Keys.psk])
    XCTAssertTrue(PropertyListSerialization.propertyList(encoded, isValidFor: .binary))

    let decoded = try WatchKeySyncPayload.decode(encoded)
    XCTAssertEqual(decoded.message, .deletePSK)
    XCTAssertEqual(decoded.updatedAt, 1_767_000_010)
  }

  func testEncodeRejectsInvalidLengthAllZeroAndBadTimestamp() {
    XCTAssertThrowsError(try WatchKeySyncPayload.encode(.setPSK(Data()))) { error in
      XCTAssertEqual(
        error as? WatchKeySyncError,
        .invalidPSKLength(expected: 32, actual: 0)
      )
    }
    XCTAssertThrowsError(try WatchKeySyncPayload.encode(.setPSK(Data(repeating: 0xAB, count: 31))))
    { error in
      XCTAssertEqual(
        error as? WatchKeySyncError,
        .invalidPSKLength(expected: 32, actual: 31)
      )
    }
    XCTAssertThrowsError(try WatchKeySyncPayload.encode(.setPSK(Data(repeating: 0xAB, count: 33))))
    { error in
      XCTAssertEqual(
        error as? WatchKeySyncError,
        .invalidPSKLength(expected: 32, actual: 33)
      )
    }
    XCTAssertThrowsError(try WatchKeySyncPayload.encode(.setPSK(Data(repeating: 0, count: 32)))) {
      error in
      XCTAssertEqual(error as? WatchKeySyncError, .allZeroPSK)
    }
    XCTAssertThrowsError(
      try WatchKeySyncPayload.encode(.deletePSK, updatedAt: Date(timeIntervalSince1970: -1))
    ) { error in
      XCTAssertEqual(error as? WatchKeySyncError, .missingOrInvalidTimestamp)
    }
    XCTAssertThrowsError(
      try WatchKeySyncPayload.encode(.deletePSK, updatedAt: Date(timeIntervalSince1970: .nan))
    ) { error in
      XCTAssertEqual(error as? WatchKeySyncError, .missingOrInvalidTimestamp)
    }
  }

  func testDecodeRejectsEmptyAndMalformedEnvelopes() {
    assertDecodeError([:], expected: .emptyPayload)
    assertDecodeError(["action": "delete", "updated_at": 10.0], expected: .missingOrInvalidVersion)
    assertDecodeError(
      ["v": "1", "action": "delete", "updated_at": 10.0],
      expected: .missingOrInvalidVersion
    )
    assertDecodeError(
      ["v": NSNumber(value: true), "action": "delete", "updated_at": 10.0],
      expected: .missingOrInvalidVersion
    )
    assertDecodeError(
      ["v": 1.5, "action": "delete", "updated_at": 10.0],
      expected: .missingOrInvalidVersion
    )
    assertDecodeError(
      ["v": 2, "action": "delete", "updated_at": 10.0],
      expected: .unsupportedVersion(2)
    )
    assertDecodeError(["v": 1, "updated_at": 10.0], expected: .missingOrInvalidAction)
    assertDecodeError(
      ["v": 1, "action": 42, "updated_at": 10.0], expected: .missingOrInvalidAction)
    assertDecodeError(
      ["v": 1, "action": "rotate", "updated_at": 10.0],
      expected: .unknownAction("rotate")
    )
    assertDecodeError(["v": 1, "action": "delete"], expected: .missingOrInvalidTimestamp)
    assertDecodeError(
      ["v": 1, "action": "delete", "updated_at": NSNumber(value: true)],
      expected: .missingOrInvalidTimestamp
    )
    assertDecodeError(
      ["v": 1, "action": "delete", "updated_at": Double.infinity],
      expected: .missingOrInvalidTimestamp
    )
    assertDecodeError(
      ["v": 1, "action": "delete", "updated_at": Double.nan],
      expected: .missingOrInvalidTimestamp
    )
    assertDecodeError(
      ["v": 1, "action": "delete", "updated_at": -0.5],
      expected: .missingOrInvalidTimestamp
    )
  }

  func testDecodeRejectsMalformedAndAllZeroPSKAndUnexpectedDeletePSK() {
    assertDecodeError(
      ["v": 1, "action": "set", "updated_at": 10.0],
      expected: .missingOrInvalidPSK
    )
    assertDecodeError(
      ["v": 1, "action": "set", "psk": String(repeating: "aa", count: 32), "updated_at": 10.0],
      expected: .missingOrInvalidPSK
    )
    assertDecodeError(
      ["v": 1, "action": "set", "psk": Data(), "updated_at": 10.0],
      expected: .invalidPSKLength(expected: 32, actual: 0)
    )
    assertDecodeError(
      ["v": 1, "action": "set", "psk": Data(repeating: 0x11, count: 16), "updated_at": 10.0],
      expected: .invalidPSKLength(expected: 32, actual: 16)
    )
    assertDecodeError(
      ["v": 1, "action": "set", "psk": Data(repeating: 0x11, count: 33), "updated_at": 10.0],
      expected: .invalidPSKLength(expected: 32, actual: 33)
    )
    assertDecodeError(
      ["v": 1, "action": "set", "psk": Data(repeating: 0, count: 32), "updated_at": 10.0],
      expected: .allZeroPSK
    )
    assertDecodeError(
      ["v": 1, "action": "delete", "psk": sampleKey(), "updated_at": 10.0],
      expected: .unexpectedPSKOnDelete
    )
  }

  func testSyncRequestEncodingAndValidation() {
    let request = WatchKeySyncPayload.encodeSyncRequest()
    XCTAssertTrue(WatchKeySyncPayload.isSyncRequest(request))
    XCTAssertFalse(WatchKeySyncPayload.isSyncRequest([:]))
    XCTAssertFalse(WatchKeySyncPayload.isSyncRequest(["v": 2, "action": "request_sync"]))
    XCTAssertFalse(
      WatchKeySyncPayload.isSyncRequest(["v": NSNumber(value: true), "action": "request_sync"])
    )
    XCTAssertFalse(WatchKeySyncPayload.isSyncRequest(["v": 1, "action": "delete"]))
  }

  func testApplyIncomingPayloadSavesDeletesAndIgnoresStaleOrDuplicate() throws {
    let store = InMemoryPSKStore()
    let sync = WatchKeySync(pskStore: store, defaults: defaults)
    var changeCount = 0
    sync.onPSKChanged = { changeCount += 1 }

    let key1 = sampleKey(seed: 1)
    let key2 = sampleKey(seed: 9)
    let set1 = try WatchKeySyncPayload.encode(
      .setPSK(key1),
      updatedAt: Date(timeIntervalSince1970: 100)
    )
    let delete2 = try WatchKeySyncPayload.encode(
      .deletePSK,
      updatedAt: Date(timeIntervalSince1970: 101)
    )
    let set3 = try WatchKeySyncPayload.encode(
      .setPSK(key2),
      updatedAt: Date(timeIntervalSince1970: 102)
    )

    XCTAssertEqual(try sync.applyIncomingPayload(set1), .setPSK(key1))
    XCTAssertEqual(store.stored, key1)
    XCTAssertEqual(store.saveCount, 1)
    XCTAssertEqual(changeCount, 1)

    // Duplicate delivery at the same timestamp is ignored without rewriting Keychain.
    XCTAssertNil(try sync.applyIncomingPayload(set1))
    XCTAssertEqual(store.saveCount, 1)
    XCTAssertEqual(changeCount, 1)

    // Malformed or empty payload throws and leaves the stored key intact.
    XCTAssertThrowsError(try sync.applyIncomingPayload([:]))
    XCTAssertEqual(store.stored, key1)

    // Newer delete removes the key; a delayed older set must not resurrect it.
    XCTAssertEqual(try sync.applyIncomingPayload(delete2), .deletePSK)
    XCTAssertNil(store.stored)
    XCTAssertEqual(store.deleteCount, 1)
    XCTAssertEqual(changeCount, 2)

    XCTAssertNil(try sync.applyIncomingPayload(set1))
    XCTAssertNil(store.stored)
    XCTAssertEqual(store.saveCount, 1)

    // A strictly newer rotated key applies cleanly.
    XCTAssertEqual(try sync.applyIncomingPayload(set3), .setPSK(key2))
    XCTAssertEqual(store.stored, key2)
    XCTAssertEqual(changeCount, 3)
  }

  func testBuildCurrentPayloadIsMonotonicAndFailsClosedOnLoadError() throws {
    let store = InMemoryPSKStore()
    store.stored = sampleKey(seed: 3)
    let sync = WatchKeySync(pskStore: store, defaults: defaults)
    let sameInstant = Date(timeIntervalSince1970: 500)

    let first = try sync.buildCurrentPayload(now: sameInstant)
    let second = try sync.buildCurrentPayload(now: sameInstant)
    let firstEnv = try WatchKeySyncPayload.decode(first.payload)
    let secondEnv = try WatchKeySyncPayload.decode(second.payload)
    XCTAssertEqual(firstEnv.message, .setPSK(sampleKey(seed: 3)))
    XCTAssertGreaterThan(secondEnv.updatedAt, firstEnv.updatedAt)

    // A transient Keychain read error must throw instead of emitting `.deletePSK`.
    store.loadError = KeychainPSKError.unhandledStatus(errSecInteractionNotAllowed)
    XCTAssertThrowsError(try sync.buildCurrentPayload(now: Date(timeIntervalSince1970: 600)))

    // Clear error and remove key -> explicit `.deletePSK`.
    store.loadError = nil
    store.stored = nil
    let deleted = try sync.buildCurrentPayload(now: Date(timeIntervalSince1970: 601))
    XCTAssertEqual(deleted.message, .deletePSK)
    XCTAssertNil(deleted.payload[WatchKeySyncPayload.Keys.psk])
  }

  func testStartSkipsWCSessionActivationInsideXCTestHost() {
    XCTAssertNotNil(ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"])
    let sync = WatchKeySync(pskStore: InMemoryPSKStore(), defaults: defaults)
    sync.start()
    XCTAssertFalse(sync.hasAttachedSession)
    XCTAssertFalse(sync.isActivated)
    XCTAssertFalse(WatchKeySync.shared.hasAttachedSession)
  }
}
