import CryptoKit
import Foundation
import PlugviewCore
import Testing

@Suite struct EntitlementTests {
    private let key = Curve25519.Signing.PrivateKey()
    private let deviceID = UUID()

    private func base64URL(_ data: Data) -> String {
        data.base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing("=", with: "")
    }

    private func token(version: Int = 1, deviceIDHash hash: String? = nil, signedBy signer: Curve25519.Signing.PrivateKey? = nil) throws -> String {
        let payload = Data(
            """
            {"version":\(version),"licenseId":"0b7a2a52-4a43-4b57-9f8e-111111111111","plan":"PRO","features":["REPLAY"],\
            "deviceIdHash":"\(hash ?? deviceIDHash(deviceID))","issuedAt":"2026-12-01T00:00:00.000Z",\
            "refreshAfter":"2026-12-31T00:00:00.000Z","expiresAt":"2027-01-14T00:00:00.000Z"}
            """.utf8)
        return base64URL(payload) + "." + base64URL(try (signer ?? key).signature(for: payload))
    }

    @Test func aSignedTokenIsActiveUntilItExpires() throws {
        let entitlement = try verifyEntitlement(try token(), publicKey: key.publicKey, deviceID: deviceID)
        let formatter = ISO8601DateFormatter()
        let before = try #require(formatter.date(from: "2026-12-30T00:00:00Z"))
        let grace = try #require(formatter.date(from: "2027-01-10T00:00:00Z"))
        let after = try #require(formatter.date(from: "2027-01-14T00:00:00Z"))
        #expect(entitlement.isActive(at: before) && !entitlement.needsRefresh(at: before))
        #expect(entitlement.isActive(at: grace) && entitlement.needsRefresh(at: grace))
        #expect(!entitlement.isActive(at: after))
    }

    @Test func anotherKeyOrAChangedPayloadIsRefused() throws {
        let forged = try token(signedBy: Curve25519.Signing.PrivateKey())
        #expect(throws: EntitlementError.badSignature) { try verifyEntitlement(forged, publicKey: key.publicKey, deviceID: deviceID) }
        let parts = try token().split(separator: ".")
        let changed = base64URL(Data(#"{"version":1,"expiresAt":"2099-01-01T00:00:00.000Z"}"#.utf8)) + "." + parts[1]
        #expect(throws: EntitlementError.badSignature) { try verifyEntitlement(changed, publicKey: key.publicKey, deviceID: deviceID) }
    }

    @Test func anotherDevicesTokenIsRefused() throws {
        let other = try token(deviceIDHash: deviceIDHash(UUID()))
        #expect(throws: EntitlementError.otherDevice) { try verifyEntitlement(other, publicKey: key.publicKey, deviceID: deviceID) }
    }

    @Test func aNewerVersionOrGarbageIsRefused() throws {
        let newer = try token(version: 2)
        #expect(throws: EntitlementError.unsupportedVersion) { try verifyEntitlement(newer, publicKey: key.publicKey, deviceID: deviceID) }
        for text in ["", ".", "a", "a.b.c", "??.??"] {
            #expect(throws: (any Error).self) { try verifyEntitlement(text, publicKey: key.publicKey, deviceID: deviceID) }
        }
    }
}
