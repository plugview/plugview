import Foundation
import Observation

/// The result of the last check for a newer plugview release.
public enum UpdateStatus: Equatable, Sendable {
    case notChecked
    case checking
    case upToDate
    /// A newer release, with its download; `canInstall` when plugview can install it in place and relaunch.
    case available(version: String, url: URL, canInstall: Bool)
    /// Downloading (progress 0...1) or installing a release.
    case installing(version: String, progress: Double)
    /// Installing failed; the release can still be downloaded by hand.
    case installFailed(version: String, url: URL, reason: String)
    /// The check could not finish, e.g. offline.
    case failed
}

/// What the menu bar panel and the settings window's General pane show: the app's own settings and the update check.
///
/// Owned by the app delegate, which saves every change and acts on it.
@MainActor
@Observable
public final class MenuBarModel {
    public var isWindowOpen = true
    /// e.g. "1920×1080 @ 60 fps · audio from UGREEN 25773" while playing.
    public var playingDetails = ""
    public var opensOnPlugIn = true
    public var keepsRunningInMenuBar = true
    public var launchesAtLogin = false
    /// Only an app in a bundle can be a login item.
    public var canLaunchAtLogin = false
    /// Set when macOS needs the user to approve the login item in System Settings.
    public var launchAtLoginNote: String?
    public var checksForUpdates = true
    public var updateStatus = UpdateStatus.notChecked
    public let version: String

    public var openWindow: () -> Void = {}
    public var openSettings: () -> Void = {}
    public var openClips: () -> Void = {}
    public var setOpensOnPlugIn: (Bool) -> Void = { _ in }
    public var setKeepsRunningInMenuBar: (Bool) -> Void = { _ in }
    public var setLaunchesAtLogin: (Bool) -> Void = { _ in }
    public var setChecksForUpdates: (Bool) -> Void = { _ in }
    public var checkForUpdates: () -> Void = {}
    public var installUpdate: () -> Void = {}
    public var quit: () -> Void = {}

    public init(version: String) {
        self.version = version
    }
}
