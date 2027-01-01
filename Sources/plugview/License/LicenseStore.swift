import Foundation

/// This Mac's device ID and entitlement, in a file only this user can read.
///
/// The ID is random, made on the first activation; it says nothing about the hardware.
///
/// Not the Keychain yet: without a Developer ID every update looks like another app to it, and macOS would ask for the
/// Mac's password after each one.
/// shortcut: a copied file carries Pro to another Mac, move it to the Keychain once releases are signed.
enum LicenseStore {
    private struct Contents: Codable {
        var deviceID: UUID?
        var entitlement: String?
    }

    private static let file = URL.applicationSupportDirectory.appending(path: "plugview/license.json")

    static var entitlement: String? { read().entitlement }

    static func saveEntitlement(_ token: String) throws {
        var contents = read()
        contents.entitlement = token
        try write(contents)
    }

    static func deleteEntitlement() {
        var contents = read()
        contents.entitlement = nil
        do { try write(contents) } catch { try? FileManager.default.removeItem(at: file) }
    }

    static func deviceID() throws -> UUID {
        var contents = read()
        if let saved = contents.deviceID { return saved }
        let new = UUID()
        contents.deviceID = new
        try write(contents)
        return new
    }

    private static func read() -> Contents {
        (try? JSONDecoder().decode(Contents.self, from: Data(contentsOf: file))) ?? Contents()
    }

    private static func write(_ contents: Contents) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(contents).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}
