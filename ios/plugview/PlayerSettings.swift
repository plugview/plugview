import Foundation
import PlugviewCore

/// The iPad app's saved choices, under the same keys as the Mac app's where they mean the same thing.
@MainActor
struct PlayerSettings {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Key.volumePercent: 100, Key.playsOnConnect: true, Key.keepsScreenAwake: true, Key.watchesSignal: true])
    }

    /// The device the user picked last.
    var preferredDeviceID: String? {
        get { defaults.string(forKey: Key.preferredDeviceID) }
        nonmutating set { defaults.set(newValue, forKey: Key.preferredDeviceID) }
    }

    var volumePercent: Int {
        get { defaults.integer(forKey: Key.volumePercent) }
        nonmutating set { defaults.set(newValue, forKey: Key.volumePercent) }
    }

    var isMuted: Bool {
        get { defaults.bool(forKey: Key.isMuted) }
        nonmutating set { defaults.set(newValue, forKey: Key.isMuted) }
    }

    /// The picture fills the screen (cropping the edges) instead of fitting inside it.
    var isFilling: Bool {
        get { defaults.bool(forKey: Key.isFilling) }
        nonmutating set { defaults.set(newValue, forKey: Key.isFilling) }
    }

    var aspect: AspectPreset {
        get { defaults.string(forKey: Key.aspect).flatMap(AspectPreset.init(rawValue:)) ?? .automatic }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.aspect) }
    }

    /// The shape cuts off the console's side bars instead of squeezing the picture.
    var cropsToShape: Bool {
        get { defaults.bool(forKey: Key.cropsToShape) }
        nonmutating set { defaults.set(newValue, forKey: Key.cropsToShape) }
    }

    var playsOnConnect: Bool {
        get { defaults.bool(forKey: Key.playsOnConnect) }
        nonmutating set { defaults.set(newValue, forKey: Key.playsOnConnect) }
    }

    var keepsScreenAwake: Bool {
        get { defaults.bool(forKey: Key.keepsScreenAwake) }
        nonmutating set { defaults.set(newValue, forKey: Key.keepsScreenAwake) }
    }

    var watchesSignal: Bool {
        get { defaults.bool(forKey: Key.watchesSignal) }
        nonmutating set { defaults.set(newValue, forKey: Key.watchesSignal) }
    }

    var allowsRecording: Bool {
        get { defaults.bool(forKey: Key.allowsRecording) }
        nonmutating set { defaults.set(newValue, forKey: Key.allowsRecording) }
    }

    var keepsReplay: Bool {
        get { defaults.bool(forKey: Key.keepsReplay) }
        nonmutating set { defaults.set(newValue, forKey: Key.keepsReplay) }
    }

    /// The first-run screen was seen; later launches go straight to the permission prompts or the card.
    var hasSeenWelcome: Bool {
        get { defaults.bool(forKey: Key.hasSeenWelcome) }
        nonmutating set { defaults.set(newValue, forKey: Key.hasSeenWelcome) }
    }

    /// The mode picked for a device; `nil` means automatic.
    func modeChoice(forDevice uniqueID: String) -> ModeChoice? {
        (defaults.dictionary(forKey: Key.modeChoices)?[uniqueID] as? String).flatMap(ModeChoice.init(key:))
    }

    func setModeChoice(_ choice: ModeChoice?, forDevice uniqueID: String) {
        var choices = defaults.dictionary(forKey: Key.modeChoices) ?? [:]
        choices[uniqueID] = choice?.key
        defaults.set(choices, forKey: Key.modeChoices)
    }

    private enum Key {
        static let preferredDeviceID = "PreferredVideoDeviceID"
        static let modeChoices = "VideoModeChoices"
        static let volumePercent = "VolumePercent"
        static let isMuted = "IsMuted"
        static let isFilling = "IsFilling"
        static let aspect = "AspectPreset"
        static let cropsToShape = "CropsToShape"
        static let playsOnConnect = "PlaysOnConnect"
        static let keepsScreenAwake = "KeepsScreenAwake"
        static let watchesSignal = "WatchesSignal"
        static let hasSeenWelcome = "HasSeenWelcome"
        static let allowsRecording = "AllowsRecording"
        static let keepsReplay = "KeepsReplay"
    }
}
