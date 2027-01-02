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

    /// How a card's picture and sound are set up.
    ///
    /// Without a device, or for a choice a card has not made, the setup for every card.
    func pictureSetup(forDevice uniqueID: String?) -> PictureSetup {
        let plain = PictureSetup()
        return PictureSetup(
            aspect: cardValue(Key.aspect, uniqueID).flatMap(AspectPreset.init(rawValue:)) ?? plain.aspect,
            cropsToShape: cardValue(Key.cropsToShape, uniqueID) ?? plain.cropsToShape,
            usesWholePixels: cardValue(Key.usesWholePixels, uniqueID) ?? plain.usesWholePixels,
            look: cardValue(Key.look, uniqueID).flatMap(PictureLook.init(rawValue:)) ?? plain.look,
            lookStrength: cardValue(Key.lookStrength, uniqueID).flatMap(LookStrength.init(rawValue:)) ?? plain.lookStrength,
            expandsLimitedRange: uniqueID.map(expandsLimitedRange) ?? false,
            audioDelayMs: min(AudioDelay.maxMs, max(0, cardValue(Key.audioDelayMs, uniqueID) ?? plain.audioDelayMs)))
    }

    /// Stores only what changed, so a card keeps following the setup for every card in everything else.
    func setPictureSetup(_ setup: PictureSetup, forDevice uniqueID: String?) {
        let saved = pictureSetup(forDevice: uniqueID)
        if setup.aspect != saved.aspect { setCardValue(setup.aspect.rawValue, Key.aspect, uniqueID) }
        if setup.cropsToShape != saved.cropsToShape { setCardValue(setup.cropsToShape, Key.cropsToShape, uniqueID) }
        if setup.usesWholePixels != saved.usesWholePixels { setCardValue(setup.usesWholePixels, Key.usesWholePixels, uniqueID) }
        if setup.look != saved.look { setCardValue(setup.look.rawValue, Key.look, uniqueID) }
        if setup.lookStrength != saved.lookStrength { setCardValue(setup.lookStrength.rawValue, Key.lookStrength, uniqueID) }
        if setup.audioDelayMs != saved.audioDelayMs { setCardValue(setup.audioDelayMs, Key.audioDelayMs, uniqueID) }
        if let uniqueID, setup.expandsLimitedRange != saved.expandsLimitedRange {
            setExpandsLimitedRange(setup.expandsLimitedRange, forDevice: uniqueID)
        }
    }

    /// The card's own value under `<key>s`, a dictionary by device, or the one for every card under `key`.
    private func cardValue<Value>(_ key: String, _ uniqueID: String?) -> Value? {
        uniqueID.flatMap { defaults.dictionary(forKey: key + "s")?[$0] as? Value } ?? defaults.object(forKey: key) as? Value
    }

    private func setCardValue(_ value: Any, _ key: String, _ uniqueID: String?) {
        guard let uniqueID else {
            defaults.set(value, forKey: key)
            return
        }
        var values = defaults.dictionary(forKey: key + "s") ?? [:]
        values[uniqueID] = value
        defaults.set(values, forKey: key + "s")
    }

    /// Saved console setups, in the order they were made.
    var profiles: [ConsoleProfile] {
        get { defaults.data(forKey: Key.profiles).flatMap { try? JSONDecoder().decode([ConsoleProfile].self, from: $0) } ?? [] }
        nonmutating set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Key.profiles) }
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

    /// A USB audio input per video device, absent for automatic matching.
    var audioInputIDs: [String: String] {
        get { defaults.dictionary(forKey: Key.audioInputIDs) as? [String: String] ?? [:] }
        nonmutating set { defaults.set(newValue, forKey: Key.audioInputIDs) }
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
        static let audioInputIDs = "AudioInputIDs"
        static let modeChoices = "VideoModeChoices"
        static let expandsLimitedRange = "ExpandsLimitedRange"
        static let opensOnPlugIn = "OpensOnPlugIn"
        static let keepsRunningInMenuBar = "KeepsRunningInMenuBar"
        static let checksForUpdates = "ChecksForUpdates"
        static let lastUpdateCheck = "LastUpdateCheck"
        static let volumePercent = "VolumePercent"
        static let watchesSignal = "WatchesSignal"
        static let aspect = "AspectPreset"
        static let cropsToShape = "CropsToShape"
        static let usesWholePixels = "WholePixelScale"
        static let look = "PictureLook"
        static let lookStrength = "LookStrength"
        static let audioDelayMs = "AudioDelay"
        static let profiles = "ConsoleProfiles"
        static let replayLength = "ReplaySeconds"
        static let recordingQuality = "RecordingQuality"
        static let recordingDirectory = "RecordingDirectory"
        static let allowsRecording = "AllowsRecording"
        static let keepsReplay = "KeepsReplay"
    }
}
