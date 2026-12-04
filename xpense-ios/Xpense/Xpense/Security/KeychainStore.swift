import Foundation
import Security
import Crypto

/// Stores security material in the Keychain:
/// - a PBKDF2 hash of the user's passcode (never the passcode itself)
/// - the raw AES-256 "vault" key that encrypts expense notes at rest
///
/// Both items use `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, so the
/// key material disappears with the user's device account.
///
/// Security note for v1 (documented in README): a fixed 16-byte KDF salt is
/// used. The passcode hash only gates the UI; the real at-rest protection
/// is the Keychain-stored AES vault key.
enum KeychainStore {
    private static let service = "com.sanketh.xpense.security"
    private static let keyPasscode = "passcode"
    private static let keyVault = "vaultKey"

    /// Fixed 16-byte KDF salt. See the note above.
    private static var fixedSalt: Data { Data("xpense-vault-s1".utf8) }

    // MARK: Public API

    static var hasPasscode: Bool {
        item(forKey: keyPasscode) != nil
    }

    /// The raw AES-256 key. nil until setup creates it.
    static var vaultKey: Data? {
        item(forKey: keyVault)?.data
    }

    /// First launch only: store the passcode hash + generate the vault key.
    static func createPasscode(_ passcode: String) throws {
        upsert(key: keyPasscode, data: hash(passcode: passcode))
        setVaultKey()
    }

    /// Every unlock attempt.
    static func verifyPasscode(_ passcode: String) -> Bool {
        guard let stored = item(forKey: keyPasscode)?.data, !stored.isEmpty else { return false }
        return stored == hash(passcode: passcode)
    }

    /// One-time generation of a 256-bit AES key kept in the Keychain.
    static func setVaultKey() {
        if item(forKey: keyVault) != nil { return }
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = bytes.withUnsafeMutableBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return -1 }
            return SecRandomCopyBytes(kSecRandomDefault, 32, base)
        }
        guard status == 0 else {
            print("Xpense: could not generate vault key")
            return
        }
        upsert(key: keyVault, data: Data(bytes))
    }

    /// "Erase all data" support — wipes only Xpense's security items.
    static func wipeAll() {
        [keyPasscode, keyVault].forEach { key in
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: key,
            ]
            SecItemDelete(query as CFDictionary)
        }
    }

    // MARK: PBKDF2 (SHA-256, 600 000 rounds) via CryptoKit

    private static func hash(passcode: String) -> Data {
        guard let key = try? PBKDF2<SHA256>.deriveKey(
            password: Data(passcode.utf8),
            salt: fixedSalt,
            rounds: 600_000,
            outputLength: 32
        ) else { return Data() }
        var out = Data()
        key.withBytes { out = Data($0) }
        return out
    }

    // MARK: Keychain plumbing

    private static func item(forKey key: String) -> KeychainItem? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitFirst,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return KeychainItem(key: key, data: data)
    }

    private static func upsert(key: String, data: Data) {
        let match: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        switch SecItemUpdate(match as CFDictionary, attributes as CFDictionary) {
        case errSecSuccess:
            break
        case errSecItemNotFound:
            var addQuery = match
            addQuery.merge(attributes) { _, new in new }
            let status = SecItemAdd(addQuery as CFDictionary, nil)
            if status != errSecSuccess && status != errSecDuplicateItem {
                print("Xpense: Keychain add failed for \(key): \(status)")
            }
        default:
            print("Xpense: Keychain update failed for \(key)")
        }
    }
}

struct KeychainItem {
    let key: String
    let data: Data
}

