import Foundation

/// The os_log subsystem for plugview's state changes: `log show --predicate 'subsystem == "app.plugview.plugview"'`.
public let diagnosticsSubsystem = "app.plugview.plugview"

/// The last thing a run that did not quit normally recorded.
public struct UncleanExit: Equatable, Sendable {
    /// When the run recorded `lastEvent`; it stopped some time after.
    public let lastSeen: Date
    public let lastEvent: String

    public init(lastSeen: Date, lastEvent: String) {
        self.lastSeen = lastSeen
        self.lastEvent = lastEvent
    }
}

/// A file that exists only while plugview runs, so the next launch can tell a crash or a force quit from a quit.
///
/// Holds the time and name of the run's latest state change. Stays on this Mac (`~/Library/Logs/plugview`).
public struct RunMarker: Sendable {
    public let url: URL

    public init(directory: URL) {
        url = directory.appending(path: "running")
    }

    /// Marks this run as started; returns what the previous run recorded last if it never reached `end()`.
    public func begin(at now: Date = Date()) -> UncleanExit? {
        let previous = read()
        note("launched", at: now)
        return previous
    }

    /// Records the latest state change, overwriting the one before.
    ///
    /// Best effort: a full disk or a read-only folder only costs the next launch its notice.
    public func note(_ event: String, at now: Date = Date()) {
        let line = "\(now.timeIntervalSince1970)\t\(event.replacingOccurrences(of: "\n", with: " "))\n"
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(line.utf8).write(to: url, options: .atomic)
    }

    /// Called on a normal quit.
    public func end() {
        try? FileManager.default.removeItem(at: url)
    }

    private func read() -> UncleanExit? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let fields = text.trimmingCharacters(in: .newlines).split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
        // An unreadable marker still means the run did not end normally; its file date is the best time there is.
        if fields.count == 2, let seconds = Double(fields[0]) {
            return UncleanExit(lastSeen: Date(timeIntervalSince1970: seconds), lastEvent: String(fields[1]))
        }
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return UncleanExit(lastSeen: modified ?? Date(timeIntervalSince1970: 0), lastEvent: "unknown")
    }
}
