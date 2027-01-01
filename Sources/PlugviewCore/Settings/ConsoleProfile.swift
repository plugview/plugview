import Foundation

/// The picture and sound choices one console wants, e.g. 4:3 with scanlines for a SNES.
public struct PictureSetup: Codable, Equatable, Sendable {
    public var aspect: AspectPreset
    public var cropsToShape: Bool
    public var usesWholePixels: Bool
    public var look: PictureLook
    public var lookStrength: LookStrength
    public var expandsLimitedRange: Bool
    public var audioDelayMs: Int

    public init(
        aspect: AspectPreset = .automatic, cropsToShape: Bool = false, usesWholePixels: Bool = false, look: PictureLook = .none,
        lookStrength: LookStrength = .medium, expandsLimitedRange: Bool = false, audioDelayMs: Int = 0
    ) {
        self.aspect = aspect
        self.cropsToShape = cropsToShape
        self.usesWholePixels = usesWholePixels
        self.look = look
        self.lookStrength = lookStrength
        self.expandsLimitedRange = expandsLimitedRange
        self.audioDelayMs = audioDelayMs
    }
}

/// A setup saved under a name, to switch a card between consoles in one step.
public struct ConsoleProfile: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var setup: PictureSetup

    public init(id: UUID = UUID(), name: String, setup: PictureSetup) {
        self.id = id
        self.name = name
        self.setup = setup
    }

    public static let maxNameLength = 40

    /// A name ready to save, or `nil` when it is blank.
    public static func normalizedName(_ text: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength)
        return name.isEmpty ? nil : String(name)
    }
}

/// Adds the profile, or replaces the one with the same name (whatever its case), keeping its place in the list.
public func savingProfile(named name: String, setup: PictureSetup, in profiles: [ConsoleProfile]) -> [ConsoleProfile] {
    var profiles = profiles
    if let index = profiles.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
        profiles[index].name = name
        profiles[index].setup = setup
    } else {
        profiles.append(ConsoleProfile(name: name, setup: setup))
    }
    return profiles
}
