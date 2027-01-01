import CryptoKit
import Foundation

/// What the licensing server signs for one device, verified offline with the public key built into the app.
public struct Entitlement: Equatable, Sendable {
    public let licenseID: String
    public let plan: String
    public let features: [String]
    public let refreshAfter: Date
    /// Pro turns off after this: 30 days plus 14 of offline grace from the last refresh.
    public let expiresAt: Date

    public func isActive(at date: Date) -> Bool { date < expiresAt }
    public func needsRefresh(at date: Date) -> Bool { date >= refreshAfter }
}

public enum EntitlementError: Error, Equatable {
    case malformed
    case badSignature
    case unsupportedVersion
    case otherDevice
}

/// Checks a `base64url(payload).base64url(signature)` token and returns what it grants.
///
/// The signature covers the exact payload bytes, so they are verified before anything in them is read. Expiry is not
/// an error here: an expired token still identifies the license to refresh.
public func verifyEntitlement(_ token: String, publicKey: Curve25519.Signing.PublicKey, deviceID: UUID) throws -> Entitlement {
    let parts = token.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 2, let payload = Data(base64URL: parts[0]), let signature = Data(base64URL: parts[1]) else {
        throw EntitlementError.malformed
    }
    guard publicKey.isValidSignature(signature, for: payload) else { throw EntitlementError.badSignature }
    guard let claims = try? JSONDecoder().decode(Claims.self, from: payload), let refreshAfter = date(claims.refreshAfter),
        let expiresAt = date(claims.expiresAt)
    else { throw EntitlementError.malformed }
    guard claims.version == 1 else { throw EntitlementError.unsupportedVersion }
    guard claims.deviceIdHash == deviceIDHash(deviceID) else { throw EntitlementError.otherDevice }
    return Entitlement(
        licenseID: claims.licenseId, plan: claims.plan, features: claims.features, refreshAfter: refreshAfter, expiresAt: expiresAt)
}

/// SHA-256 hex of the lowercased ID, as the server computes it.
public func deviceIDHash(_ deviceID: UUID) -> String {
    SHA256.hash(data: Data(deviceID.uuidString.lowercased().utf8)).map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
}

private struct Claims: Decodable {
    let version: Int
    let licenseId: String
    let plan: String
    let features: [String]
    let deviceIdHash: String
    let refreshAfter: String
    let expiresAt: String
}

/// The server writes `Date.toISOString()`, which always has milliseconds.
private func date(_ text: String) -> Date? {
    try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text)
}

extension Data {
    fileprivate init?(base64URL text: Substring) {
        var base64 = String(text).replacing("-", with: "+").replacing("_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        self.init(base64Encoded: base64)
    }
}
