import CryptoKit
import Foundation

/// The licensing server and the public key its entitlements are checked with.
struct LicenseConfiguration {
    let server: URL
    let publicKey: Curve25519.Signing.PublicKey

    /// `nil` hides everything about Pro.
    ///
    /// Release builds have none until Pro is on sale: set the production server and key here then. Debug builds read
    /// them from `PLUGVIEW_LICENSE_SERVER` and `PLUGVIEW_LICENSE_KEY` (base64) to test against a local server; a release
    /// build must never take the key from outside, or anyone could sign their own license.
    static var current: LicenseConfiguration? {
        #if DEBUG
            let environment = ProcessInfo.processInfo.environment
            guard let server = environment["PLUGVIEW_LICENSE_SERVER"].flatMap(URL.init(string:)),
                let key = environment["PLUGVIEW_LICENSE_KEY"].flatMap({ Data(base64Encoded: $0) }),
                let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: key)
            else { return nil }
            return LicenseConfiguration(server: server, publicKey: publicKey)
        #else
            return nil
        #endif
    }
}
