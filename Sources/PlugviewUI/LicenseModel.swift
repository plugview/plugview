import Foundation
import Observation

/// Where this Mac stands with plugview Pro.
public enum LicenseStatus: Equatable, Sendable {
    case none
    case active(refreshedUntil: Date)
    /// The offline grace is over; going online once renews it.
    case expired
}

/// The Pro pane's state; the app talks to the licensing server and the Keychain.
@MainActor
@Observable
public final class LicenseModel {
    public var status = LicenseStatus.none
    public var isWorking = false
    /// What went wrong last, translated.
    public var errorMessage: String?
    public var activate: (String) -> Void = { _ in }
    public var refresh: () -> Void = {}
    public var deactivate: () -> Void = {}

    public init() {}
}
