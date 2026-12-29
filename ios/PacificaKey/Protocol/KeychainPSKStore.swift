import CryptoKit
import Foundation
import Security

/// Errors thrown while reading, writing, or deleting the 32-byte BLE PSK.
enum KeychainPSKError: Error, Equatable, LocalizedError {
  case invalidKeyLength(Int)
  case unexpectedItemData
  case unhandledStatus(OSStatus)

  var errorDescription: String? {
    switch self {
    case .invalidKeyLength(let count):
      return "Pre-shared key must be exactly 32 bytes (got \(count))."
    case .unexpectedItemData:
      return "Stored Keychain item did not contain valid key bytes."
    case .unhandledStatus(let status):
      if let message = SecCopyErrorMessageString(status, nil) as String? {
        return "Keychain error (\(status)): \(message)"
      }
      return "Keychain error (\(status))."
    }
  }
}

/// Errors thrown when parsing a user-supplied hex string or QR payload into a PSK.
enum PSKParseError: Error, Equatable, LocalizedError {
  case empty
  case invalidHex
  case invalidLength(expectedBytes: Int, actualBytes: Int)
  case allZeroKey
  case unsupportedQRVersion(String)

  var errorDescription: String? {
    switch self {
    case .empty:
      return "Enter or scan a 64-character hexadecimal key."
    case .invalidHex:
      return "Key contains invalid characters. Expected hexadecimal digits (0-9, a-f)."
    case .invalidLength(let expected, let actual):
      return "Key must be \(expected) bytes (\(expected * 2) hex characters); got \(actual) bytes."
    case .allZeroKey:
      return "All-zero key is rejected. Generate a unique random 32-byte key."
    case .unsupportedQRVersion(let version):
      return "Unsupported pairing QR version '\(version)' (expected 1)."
    }
  }
}

/// Abstraction over persistent 32-byte PSK storage.
protocol PSKStoring {
  func load() throws -> Data?
  func save(_ key: Data) throws
  func delete() throws
}

/// Stores the 32-byte BLE HMAC-SHA256 PSK in the local iOS/watchOS Keychain using
/// `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` so background BLE restoration and App Intents
/// can authenticate after first unlock without migrating the key via backups or syncing it to
/// iCloud.
struct KeychainPSKStore: PSKStoring, Sendable {
  static let keyLength = 32
  static let defaultService = "com.danielsuo.pacificakey"
  static let defaultAccount = "ble-psk-v1"

  let service: String
  let account: String

  init(service: String = defaultService, account: String = defaultAccount) {
    self.service = service
    self.account = account
  }

  private var baseQuery: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
    ]
  }

  func load() throws -> Data? {
    var query = baseQuery
    query[kSecReturnData as String] = kCFBooleanTrue
    query[kSecMatchLimit as String] = kSecMatchLimitOne

    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    switch status {
    case errSecSuccess:
      guard let data = item as? Data else {
        throw KeychainPSKError.unexpectedItemData
      }
      guard data.count == Self.keyLength else {
        throw KeychainPSKError.invalidKeyLength(data.count)
      }
      return data
    case errSecItemNotFound:
      return nil
    default:
      throw KeychainPSKError.unhandledStatus(status)
    }
  }

  func save(_ key: Data) throws {
    guard key.count == Self.keyLength else {
      throw KeychainPSKError.invalidKeyLength(key.count)
    }

    let attributesToUpdate: [String: Any] = [
      kSecValueData as String: key,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]

    let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
    if updateStatus == errSecSuccess {
      return
    }
    guard updateStatus == errSecItemNotFound else {
      throw KeychainPSKError.unhandledStatus(updateStatus)
    }

    var addQuery = baseQuery
    addQuery[kSecValueData as String] = key
    addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

    let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
    guard addStatus == errSecSuccess else {
      throw KeychainPSKError.unhandledStatus(addStatus)
    }
  }

  func delete() throws {
    let status = SecItemDelete(baseQuery as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw KeychainPSKError.unhandledStatus(status)
    }
  }

  /// Returns a short, non-secret SHA-256 fingerprint (first 4 bytes, e.g. `A1:B2:C3:D4`) for
  /// verifying that the phone and firmware share a key.
  static func fingerprint(of key: Data) -> String {
    let digest = SHA256.hash(data: key)
    return digest.prefix(4).map { String(format: "%02X", $0) }.joined(separator: ":")
  }
}

/// Pure helpers for decoding hex strings and QR-code PSK payloads.
enum PSKParser {
  /// Parses a 32-byte PSK from raw hex (optional `0x` prefix, spaces, colons, or hyphens) or the
  /// canonical QR URI `pacificakey://psk?v=1&key=<64-hex>` defined in `protocol/PROTOCOL.md` §5.4.
  static func parse(_ rawInput: String) throws -> Data {
    let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      throw PSKParseError.empty
    }

    let candidate = try extractCandidateHex(from: trimmed)
    var cleaned = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
    if cleaned.hasPrefix("0x") || cleaned.hasPrefix("0X") {
      cleaned.removeFirst(2)
    }
    cleaned = cleaned.filter { !$0.isWhitespace && $0 != ":" && $0 != "-" }

    guard !cleaned.isEmpty else {
      throw PSKParseError.empty
    }
    guard let data = decodeStrictHex(cleaned) else {
      throw PSKParseError.invalidHex
    }
    guard data.count == KeychainPSKStore.keyLength else {
      throw PSKParseError.invalidLength(
        expectedBytes: KeychainPSKStore.keyLength,
        actualBytes: data.count
      )
    }
    guard data.contains(where: { $0 != 0 }) else {
      throw PSKParseError.allZeroKey
    }
    return data
  }

  /// Decodes an even-length string containing strictly ASCII hex characters.
  static func decodeStrictHex(_ hex: String) -> Data? {
    let utf8 = Array(hex.utf8)
    guard utf8.count.isMultiple(of: 2) else { return nil }
    var bytes = Data(capacity: utf8.count / 2)
    var index = 0
    while index < utf8.count {
      guard let hi = hexNibble(utf8[index]), let lo = hexNibble(utf8[index + 1]) else {
        return nil
      }
      bytes.append((hi << 4) | lo)
      index += 2
    }
    return bytes
  }

  /// Encodes bytes as lowercase hexadecimal.
  static func encodeHex(_ data: Data) -> String {
    data.map { String(format: "%02x", $0) }.joined()
  }

  private static func extractCandidateHex(from input: String) throws -> String {
    if input.lowercased().hasPrefix("pacificakey://"),
      let components = URLComponents(string: input)
    {
      if let versionItem = components.queryItems?.first(where: { $0.name.lowercased() == "v" }),
        let version = versionItem.value,
        version != "1"
      {
        throw PSKParseError.unsupportedQRVersion(version)
      }
      if let keyItem = components.queryItems?.first(where: {
        $0.name.lowercased() == "key" || $0.name.lowercased() == "psk"
      }), let value = keyItem.value {
        return value
      }
      let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
      if !path.isEmpty {
        return path
      }
      throw PSKParseError.empty
    }
    return input
  }

  private static func hexNibble(_ byte: UInt8) -> UInt8? {
    switch byte {
    case 0x30...0x39: return byte - 0x30
    case 0x41...0x46: return byte - 0x41 + 10
    case 0x61...0x66: return byte - 0x61 + 10
    default: return nil
    }
  }
}
