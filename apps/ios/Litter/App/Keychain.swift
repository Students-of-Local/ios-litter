import Foundation
import Security

enum Keychain {
    struct Failure: LocalizedError {
        let status: OSStatus

        var errorDescription: String? {
            let reason = SecCopyErrorMessageString(status, nil) as String?
            return "The Keychain did not give this device's key: \(reason ?? "unknown reason") (\(status))."
        }
    }

    static func identity() throws -> Data {
        if let saved = try read() {
            return saved
        }
        let fresh = try newIdentity()
        try add(fresh)
        return fresh
    }

    private static func item() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.sigkitten.litter.identity",
            kSecAttrAccount as String: "device",
        ]
    }

    private static func read() throws -> Data? {
        var query = item()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = found as? Data else {
            throw Failure(status: status)
        }
        return data
    }

    private static func add(_ identity: Data) throws {
        var attributes = item()
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        attributes[kSecValueData as String] = identity
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw Failure(status: status)
        }
    }
}
