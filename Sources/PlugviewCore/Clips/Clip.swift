import Foundation

/// A recording, replay, trim or screenshot on disk, as the clips library shows it.
public struct Clip: Identifiable, Equatable, Sendable {
    public let url: URL
    public let kind: ClipKind
    public let createdAt: Date
    public let byteCount: Int
    /// `nil` for a screenshot, or a movie that cannot be read.
    public let seconds: Double?

    public var id: URL { url }

    public init(url: URL, kind: ClipKind, createdAt: Date, byteCount: Int, seconds: Double?) {
        self.url = url
        self.kind = kind
        self.createdAt = createdAt
        self.byteCount = byteCount
        self.seconds = seconds
    }
}
