import Observation
import PlugviewCore

/// The choices the settings sheet edits, owned by the app and observed by `SettingsView` and the video view.
///
/// The iPad saves them when its sheet closes and reads `aspect`, `cropsToShape` and `isFilling` live to size the
/// picture; the Mac saves and applies every change at once through `onChange`.
@MainActor
@Observable
public final class PlayerOptions {
    /// The shape the picture is shown in.
    public var aspect: AspectPreset = .automatic { didSet { onChange?() } }
    /// A chosen shape cuts off what is outside it (the black bars a console adds) instead of squeezing the picture.
    public var cropsToShape = false { didSet { onChange?() } }
    // The rest of the picture and sound setup is Mac only for now, and kept per card like the shape.
    public var usesWholePixels = false { didSet { onChange?() } }
    public var look = PictureLook.none { didSet { onChange?() } }
    public var lookStrength = LookStrength.medium { didSet { onChange?() } }
    public var audioDelayMs = 0 { didSet { onChange?() } }
    /// The picture fills the screen (cropping the edges) instead of fitting inside it.
    public var isFilling = false
    /// A card plays as soon as it is connected (the one picked last, or the only one).
    public var playsOnConnect = true
    /// The screen never dims while a card plays.
    public var keepsScreenAwake = true
    /// The signal watch: "No signal" and reopening, plus the console checklist when the picture or sound is missing.
    public var watchesSignal = true { didSet { onChange?() } }
    /// The controls bar offers recording; the card plays with one more output while it is on.
    public var allowsRecording = false { didSet { onChange?() } }
    /// The last seconds are kept for instant replay; every frame is encoded while it is on.
    public var keepsReplay = false { didSet { onChange?() } }
    public var replayLength = ReplayLength.seconds30 { didSet { onChange?() } }
    public var recordingQuality = RecordingQuality.automatic { didSet { onChange?() } }
    /// Where recordings and replays go, for the settings text and the replay screen: "Photos", "Movies" or a folder.
    public var saveDestination = localized("Photos")
    /// Facts about the playing card for the settings sheet; empty while nothing plays.
    public var cardDetails: [CardDetail] = []

    /// The card the picture shape belongs to; `nil` when it is for every card without its own.
    public var pictureCardName: String?

    // The Mac's settings window.
    public var pane = SettingsPane.general
    /// Saves the current setup under a name; the name was checked with `ConsoleProfile.normalizedName`.
    public var saveProfile: (String) -> Void = { _ in }
    public var deleteProfile: (ConsoleProfile) -> Void = { _ in }
    /// The recordings folder, shortened for display, e.g. "~/Movies/plugview".
    public var recordingFolder = ""
    public var chooseRecordingFolder: () -> Void = {}
    public var showRecordingFolder: () -> Void = {}
    /// Microphone access is off, so the card plays without sound.
    public var isSoundBlocked = false
    public var openSoundPrivacySettings: () -> Void = {}
    /// Whether this copy may use the Pro features; changing it changes no saved choice.
    public var proAccess = ProAccess.preview
    /// Called after each change to a saved choice.
    public var onChange: (() -> Void)?

    public init() {}

    /// Sets saved values without reporting them back as changes.
    public func load(_ changes: (PlayerOptions) -> Void) {
        let onChange = onChange
        self.onChange = nil
        changes(self)
        self.onChange = onChange
    }
}

/// The panes of the Mac's settings window.
public enum SettingsPane: CaseIterable, Sendable {
    case general, picture, sound, recording, profiles, shortcuts, card, pro, about
}

/// One fact about the playing card, e.g. "Mode" and "1920×1080 @ 60 fps".
public struct CardDetail: Identifiable, Equatable, Sendable {
    public let label: String
    public let value: String

    public var id: String { label }

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}
