import Foundation
import CryptoKit
import Security

enum VaultError: Error { case unavailable, invalid, unsafePath }

// Only the native process handles key material. Use the local login Keychain
// so this also works outside the App Store, with an ad hoc signature.
final class Vault {
    private var cached: SymmetricKey?
    private let service: String
    init(service: String = "local.peek.laptop.reminder.archive.v1", testKey: SymmetricKey? = nil) {
        self.service = service
        cached = testKey
    }

    func clear() { cached = nil }
    private func key(create: Bool) throws -> SymmetricKey {
        if let key = cached { return key }
        let query: [String:Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "Peek local archive"
        ]
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        if status == errSecItemNotFound && create {
            var item = query
            let fresh = SymmetricKey(size: .bits256)
            item[kSecValueData as String] = fresh.withUnsafeBytes { Data($0) }
            item[kSecAttrLabel as String] = "Peek — local archive"
            let saved = SecItemAdd(item as CFDictionary, nil)
            guard saved == errSecSuccess || saved == errSecDuplicateItem else {throw VaultError.unavailable}
            // Confirm persistence before allowing any write.
            return try key(create: false)
        }
        guard status == errSecSuccess, let data = result as? Data, data.count == 32 else {
            throw VaultError.unavailable
        }
        let key = SymmetricKey(data:data)
        cached = key
        return key
    }
    func seal(_ bytes: Data, context: String, create: Bool = false) throws -> Data {
        let box = try AES.GCM.seal(bytes, using: key(create: create), authenticating: Data(context.utf8))
        guard let data = box.combined else { throw VaultError.invalid }
        return data
    }
    func open(_ bytes: Data, context: String) throws -> Data {
        do {
            return try AES.GCM.open(AES.GCM.SealedBox(combined:bytes), using:key(create:false),
                                    authenticating:Data(context.utf8))
        } catch { throw VaultError.invalid }
    }
}
