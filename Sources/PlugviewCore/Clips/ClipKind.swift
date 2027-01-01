import Foundation

/// What a file saved by plugview is, read from its name, so the library never lists (or deletes) anything else in a
/// folder the user shares with other files.
public enum ClipKind: String, CaseIterable, Sendable {
    case recording
    case replay
    /// Cut from a recording or a replay in the library.
    case trim
    case screenshot

    /// `plugview 2026-12-05 at 19.05.12.mov`, `plugview replay ….mov`, `plugview clip ….mov` or `plugview ….png`.
    public init?(fileName: String) {
        guard let dot = fileName.lastIndex(of: "."), fileName.hasPrefix("plugview ") else { return nil }
        let stem = fileName[..<dot].dropFirst("plugview ".count)
        switch fileName[fileName.index(after: dot)...].lowercased() {
        case "png" where Self.startsWithDate(stem): self = .screenshot
        case "mov" where Self.startsWithDate(stem): self = .recording
        case "mov" where stem.hasPrefix("replay "): self = .replay
        case "mov" where stem.hasPrefix("clip "): self = .trim
        default: return nil
        }
    }

    private static func startsWithDate(_ text: Substring) -> Bool {
        text.wholeMatch(of: /\d{4}-\d{2}-\d{2} at .+/) != nil
    }
}
