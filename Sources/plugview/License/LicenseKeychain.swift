import Foundation
import Security

/// This Mac's device ID and entitlement, in the login keychain.
///
/// The ID is random, made on the first activation; it says nothing about the hardware.
enum LicenseKeychain {
    private static let service = "app.plugview.plugview.license"

    static var entitlement: String? { read("entitlement") }

    static func saveEntitlement(_ token: String) throws { try write(token, to: "entitlement") }

    static func deleteEntitlement() { SecItemDelete(query("entitlement") as CFDictionary) }

    static func deviceID() throws -> UUID {
        if let saved = read("device-id").flatMap(UUID.init(uuidString:)) { return saved }
        let new = UUID()
        try write(new.uuidString, to: "device-id")
        return new
    }

    private static func query(_ account: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    private static func read(_ account: String) -> String? {
        var item: CFTypeRef?
        let request = query(account).merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func write(_ value: String, to account: String) throws {
        let data = [kSecValueData: Data(value.utf8)] as [CFString: Any]
        var status = SecItemUpdate(query(account) as CFDictionary, data as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(query(account).merging(data) { $1 } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
}
