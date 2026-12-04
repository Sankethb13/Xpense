import Foundation
import CryptoKit

/// A symmetric key stored in the Keychain (Secure Enclave-backed where
/// available). The user's passcode is *not* stored — it's only used to gate
/// unlock via Face ID / passcode, and separately we keep the raw AES key
/// under a `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` attribute so it
/// dies with the device user.
struct VaultKey {
    let raw: Data

    var symmetric: SymmetricKey {
        SymmetricKey(data: raw)
    }
}

/// AES-256-GCM encryption for sensitive fields (expense notes).
/// Output format: `salt(16) || ciphertext || tag(16)` hex-encoded.
enum CryptoBox {
    static func encrypt(plaintext: String, with key: VaultKey) -> String {
        guard let data = plaintext.data(using: .utf8) else { return "" }
        do {
            let box = try AES.GCM.seal(data, using: key.symmetric)
            return box.combined.byteHex
        } catch {
            assertionFailure("Encryption failed: \(error)")
            return ""
        }
    }

    static func decrypt(hex: String, with key: VaultKey) -> String {
        guard !hex.isEmpty, let combined = Data(hexString: hex) else { return "" }
        do {
            let box = try AES.GCM.open(combined, using: key.symmetric)
            return String(decoding: box, as: UTF8.self)
        } catch {
            // Wrong key, corrupted data, or key unavailable (e.g. Keychain
            // locked). Never crash on a decrypt failure in the UI.
            return ""
        }
    }
}

extension Data {
    /// Lowercase hex: each byte -> 2 chars.
    var byteHex: String {
        map { String(format: "%02x", $0) }.joined()
    }

    init?(hexString: String) {
        guard hexString.count % 2 == 0 else { return nil }
        var out = Data(capacity: hexString.count / 2)
        var idx = hexString.startIndex
        while idx < hexString.endIndex {
            let next = hexString.index(after: idx)
            guard let byte = UInt8(hexString[idx..<next], radix: 16) else { return nil }
            out.append(byte)
            idx = next
        }
        self = out
    }
}

/// Holds the active vault key in memory for the duration of an unlocked
/// session. `lock()` clears it so that background threads can't keep using
/// it after the app re-locks.
final class Vault: @unchecked Sendable {
    static let shared = Vault()
    private var key: VaultKey?
    private let lock = NSLock()

    var isLocked: Bool {
        lock.withLock { key == nil }
    }

    /// Load (or create on first launch) the key and make it available.
    func unlock() {
        lock.withLock {
            if let raw = KeychainStore.vaultKey {
                key = VaultKey(raw: raw)
            } else {
                KeychainStore.setVaultKey()
                key = VaultKey(raw: KeychainStore.vaultKey ?? Data(repeating: 0, count: 32))
            }
        }
    }

    func lock() {
        lock.withLock { key = nil }
    }

    func encrypt(_ text: String) -> String {
        guard let key else { return "" }
        return CryptoBox.encrypt(plaintext: text, with: key)
    }

    func decrypt(_ hex: String) -> String {
        guard let key else { return "" }
        return CryptoBox.decrypt(hex: hex, with: key)
    }
}

extension NSLocking {
    func withLock<R>(_ body: () -> R) -> R {
        lock(); defer { unlock() }
        return body()
    }
}
