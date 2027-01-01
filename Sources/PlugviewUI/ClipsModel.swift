#if os(macOS)
    import CoreGraphics
    import Foundation
    import Observation
    import PlugviewCore

    /// What the clips window shows; the app reads the folders and does the file work.
    @MainActor
    @Observable
    public final class ClipsModel {
        public enum Filter: CaseIterable, Sendable {
            case all, recordings, replays, trims, screenshots

            var kind: ClipKind? {
                switch self {
                case .all: nil
                case .recordings: .recording
                case .replays: .replay
                case .trims: .trim
                case .screenshots: .screenshot
                }
            }
        }

        /// Every clip, newest first; one that is gone also closes its detail.
        public var clips: [Clip] = [] {
            didSet { if let opened, !clips.contains(where: { $0.url == opened.url }) { self.opened = nil } }
        }
        public var hasLoaded = false
        public var filter = Filter.all
        /// The clip shown large; `nil` shows the grid.
        public var opened: Clip?
        /// What the last trim or delete could not do.
        public var errorMessage: String?
        public var isTrimming = false

        public var loadThumbnail: (Clip) async -> CGImage? = { _ in nil }
        public var trim: (Clip, ClosedRange<Double>) -> Void = { _, _ in }
        public var moveToTrash: (Clip) -> Void = { _ in }
        public var showInFinder: (Clip) -> Void = { _ in }
        public var openFolder: () -> Void = {}

        public init() {}

        public var shownClips: [Clip] {
            guard let kind = filter.kind else { return clips }
            return clips.filter { $0.kind == kind }
        }
    }
#endif
