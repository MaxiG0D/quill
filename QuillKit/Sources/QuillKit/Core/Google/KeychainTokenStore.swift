import Foundation
import Security

/// Keeps the token in the keychain, readable after the device's first unlock so mail can refresh in the background.
struct KeychainTokenStore: TokenStore {
    var service = "com.maxig0d.quill.google"
    var account = "default"

    func load() async throws -> OAuthToken? {
        if let data = try read(item) {
            return try JSONDecoder().decode(OAuthToken.self, from: data)
        }
        #if os(macOS)
        // One-time move from the old login keychain, whose access list is tied to the code signature
        // and asks for the keychain password after every re-sign. The old copy goes first: a delete
        // made after the save could reach the new copy too.
        if let data = try read(legacyItem) {
            let token = try JSONDecoder().decode(OAuthToken.self, from: data)
            SecItemDelete(legacyItem as CFDictionary)
            try await save(token)
            return token
        }
        #endif
        return nil
    }

    func save(_ token: OAuthToken) async throws {
        let data = try JSONEncoder().encode(token)
        SecItemDelete(item as CFDictionary)
        var attributes = item
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError(status: status)
        }
    }

    func clear() async throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
        #if os(macOS)
        SecItemDelete(legacyItem as CFDictionary)
        #endif
    }

    private func read(_ item: [String: Any]) throws -> Data? {
        var query = item
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = result as? Data else {
            throw KeychainError(status: status)
        }
        return data
    }

    /// Data protection keychain: no per-app access list, so re-signed builds never prompt on macOS.
    private var item: [String: Any] {
        var query = base
        query[kSecUseDataProtectionKeychain as String] = true
        return query
    }

    /// The old login keychain item. On macOS a query that leaves the keychain unnamed can also
    /// reach the data protection copy, so this one names the login keychain.
    private var legacyItem: [String: Any] {
        var query = base
        query[kSecUseDataProtectionKeychain as String] = false
        return query
    }

    private var base: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
