import Foundation
import PlugviewCore

/// The app's saved choices, in the `app.plugview.plugview` defaults domain.
///
/// A terminal launch reads only the device and mode picks, and only when opened as an app (see `AppDelegate`).
@MainActor
struct AppSettings {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.opensOnPlugIn: true,
            Key.keepsRunningInMenuBar: true,
            Key.checksForUpdates: true,
            Key.volumePercent: 100,
            Key.watchesSignal: true,
        ])
    }

    /// The device the user picked last (key kept from 0.2.0).
    var preferredDeviceID: String? {
        get { defaults.string(forKey: Key.preferredDeviceID) }
        nonmutating set { defaults.set(newValue, forKey: Key.preferredDeviceID) }
    }

    var opensOnPlugIn: Bool {
        get { defaults.bool(forKey: Key.opensOnPlugIn) }
        nonmutating set { defaults.set(newValue, forKey: Key.opensOnPlugIn) }
    }

    var keepsRunningInMenuBar: Bool {
        get { defaults.bool(forKey: Key.keepsRunningInMenuBar) }
        nonmutating set { defaults.set(newValue, forKey: Key.keepsRunningInMenuBar) }
    }

    var checksForUpdates: Bool {
        get { defaults.bool(forKey: Key.checksForUpdates) }
        nonmutating set { defaults.set(newValue, forKey: Key.checksForUpdates) }
    }

    var lastUpdateCheck: Date? {
        get { defaults.object(forKey: Key.lastUpdateCheck) as? Date }
        nonmutating set { defaults.set(newValue, forKey: Key.lastUpdateCheck) }
    }

    /// The app's volume; a terminal launch plays at `--volume`.
    ///
    /// Mute is not kept, so a launch is never silent by surprise.
    var volumePercent: Int {
        get { min(100, max(0, defaults.integer(forKey: Key.volumePercent))) }
        nonmutating set { defaults.set(newValue, forKey: Key.volumePercent) }
    }

    var watchesSignal: Bool {
        get { defaults.bool(forKey: Key.watchesSignal) }
        nonmutating set { defaults.set(newValue, forKey: Key.watchesSignal) }
    }

    /// The shape a card's picture is shown in; without a device, or for one with no choice of its own, the shape for
    /// every card.
    func aspect(forDevice uniqueID: String?) -> AspectPreset {
        let own = uniqueID.flatMap { defaults.dictionary(forKey: Key.aspects)?[$0] as? String }
        return (own ?? defaults.string(forKey: Key.aspect)).flatMap(AspectPreset.init(rawValue:)) ?? .automatic
    }

    func setAspect(_ aspect: AspectPreset, forDevice uniqueID: String?) {
        guard let uniqueID else {
            defaults.set(aspect.rawValue, forKey: Key.aspect)
            return
        }
        var aspects = defaults.dictionary(forKey: Key.aspects) ?? [:]
        aspects[uniqueID] = aspect.rawValue
        defaults.set(aspects, forKey: Key.aspects)
    }

    /// Whether the shape cuts off the console's side bars instead of squeezing the picture; kept like the shape.
    func cropsToShape(forDevice uniqueID: String?) -> Bool {
        let own = uniqueID.flatMap { defaults.dictionary(forKey: Key.cropsToShapes)?[$0] as? Bool }
        return own ?? defaults.bool(forKey: Key.cropsToShape)
    }

    func setCropsToShape(_ isOn: Bool, forDevice uniqueID: String?) {
        guard let uniqueID else {
            defaults.set(isOn, forKey: Key.cropsToShape)
            return
        }
        var values = defaults.dictionary(forKey: Key.cropsToShapes) ?? [:]
        values[uniqueID] = isOn
        defaults.set(values, forKey: Key.cropsToShapes)
    }

    /// The controls offer recording; the movie output is attached at start (opt-in).
    var allowsRecording: Bool {
        get { defaults.bool(forKey: Key.allowsRecording) }
        nonmutating set { defaults.set(newValue, forKey: Key.allowsRecording) }
    }

    /// Instant replay keeps the last seconds; every frame is encoded while it is on (opt-in).
    var keepsReplay: Bool {
        get { defaults.bool(forKey: Key.keepsReplay) }
        nonmutating set { defaults.set(newValue, forKey: Key.keepsReplay) }
    }

    var replayLength: ReplayLength {
        get { ReplayLength(rawValue: defaults.integer(forKey: Key.replayLength)) ?? .seconds30 }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.replayLength) }
    }

    var recordingQuality: RecordingQuality {
        get { defaults.string(forKey: Key.recordingQuality).flatMap(RecordingQuality.init(rawValue:)) ?? .automatic }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.recordingQuality) }
    }

    /// The folder the user chose for recordings; `nil` means `~/Movies/plugview`.
    var recordingDirectory: URL? {
        get { defaults.string(forKey: Key.recordingDirectory).map { URL(filePath: $0, directoryHint: .isDirectory) } }
        nonmutating set { defaults.set(newValue?.path, forKey: Key.recordingDirectory) }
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

    /// Whether the color-range fix is on for a device.
    func expandsLimitedRange(forDevice uniqueID: String) -> Bool {
        defaults.dictionary(forKey: Key.expandsLimitedRange)?[uniqueID] as? Bool ?? false
    }

    func setExpandsLimitedRange(_ isOn: Bool, forDevice uniqueID: String) {
        var values = defaults.dictionary(forKey: Key.expandsLimitedRange) ?? [:]
        values[uniqueID] = isOn ? true : nil
        defaults.set(values, forKey: Key.expandsLimitedRange)
    }

    private enum Key {
        static let preferredDeviceID = "PreferredVideoDeviceID"
        static let modeChoices = "VideoModeChoices"
        static let expandsLimitedRange = "ExpandsLimitedRange"
        static let opensOnPlugIn = "OpensOnPlugIn"
        static let keepsRunningInMenuBar = "KeepsRunningInMenuBar"
        static let checksForUpdates = "ChecksForUpdates"
        static let lastUpdateCheck = "LastUpdateCheck"
        static let volumePercent = "VolumePercent"
        static let watchesSignal = "WatchesSignal"
        static let aspect = "AspectPreset"
        static let aspects = "AspectPresets"
        static let cropsToShape = "CropsToShape"
        static let cropsToShapes = "CropsToShapes"
        static let replayLength = "ReplaySeconds"
        static let recordingQuality = "RecordingQuality"
        static let recordingDirectory = "RecordingDirectory"
        static let allowsRecording = "AllowsRecording"
        static let keepsReplay = "KeepsReplay"
    }
}
