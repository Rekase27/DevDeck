import Foundation
import Security

/// Stores GitHub tokens, SSH secrets, and optional AI API keys exclusively in Apple Keychain.
final class KeychainStore {
    private let service = "dev.devdeck.ios.credentials"

    func set(_ value: String?, for key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)

        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let data = value.data(using: .utf8) else {
            return
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func delete(_ key: String) {
        set(nil, for: key)
    }

    // Convenience accessors
    var githubToken: String? {
        get { get("github_token") }
        set { set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: "github_token") }
    }

    var optionalAiApiKey: String? {
        get { get("optional_ai_api_key") }
        set { set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: "optional_ai_api_key") }
    }

    func sshSecret(for profileId: String) -> String? { get("ssh_secret_\(profileId)") }
    func setSshSecret(_ secret: String?, for profileId: String) { set(secret, for: "ssh_secret_\(profileId)") }
    func deleteSshSecrets(for profileId: String) { delete("ssh_secret_\(profileId)") }
}
