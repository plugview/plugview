import Foundation
import Observation
import PlugviewCore

/// Where this Mac stands with plugview Pro.
public enum LicenseStatus: Equatable, Sendable {
    case none
    case active(refreshedUntil: Date)
    /// The offline grace is over; going online once renews it.
    case expired

    public var proAccess: ProAccess {
        if case .active = self { .unlocked } else { .locked }
    }
}

/// The Pro pane's state; the app talks to the licensing server and keeps the license.
@MainActor
@Observable
public final class LicenseModel {
    public var status = LicenseStatus.none { didSet { onStatusChange() } }
    public var isWorking = false
    /// What went wrong last, translated.
    public var errorMessage: String?
    public var activate: (String) -> Void = { _ in }
    public var refresh: () -> Void = {}
    public var deactivate: () -> Void = {}
    public var onStatusChange: () -> Void = {}
    /// The user just entered a key and it worked.
    public var didActivate: () -> Void = {}

    public init() {}
}
