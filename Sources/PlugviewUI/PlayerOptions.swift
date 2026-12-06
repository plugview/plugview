import Observation
import PlugviewCore

/// The choices the settings sheet edits, owned by the app and observed by `SettingsView` and the video view.
///
/// The app saves them when the sheet closes, and reads `aspect` and `isFilling` live to size the picture.
@MainActor
@Observable
public final class PlayerOptions {
    /// The shape the picture is shown in.
    public var aspect: AspectPreset = .automatic
    /// The picture fills the screen (cropping the edges) instead of fitting inside it.
    public var isFilling = false
    /// A card plays as soon as it is connected (the one picked last, or the only one).
    public var playsOnConnect = true
    /// The screen never dims while a card plays.
    public var keepsScreenAwake = true
    /// The signal watch: "No signal" and reopening, plus the console checklist when the picture or sound is missing.
    public var watchesSignal = true
    /// The controls bar offers recording; the card plays with one more output while it is on.
    public var allowsRecording = false
    /// The last 30 seconds are kept for instant replay; every frame is encoded while it is on.
    public var keepsReplay = false
    /// The settings sheet shows the playback section (the iPad); the Mac has those choices in its menu bar panel.
    public var showsPlaybackOptions = true
    /// Where recordings and replays go, translated, for the settings text and the replay screen: "Photos" or "Movies".
    public var saveDestination = localized("Photos")
    /// Facts about the playing card for the settings sheet; empty while nothing plays.
    public var cardDetails: [CardDetail] = []

    public init() {}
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
