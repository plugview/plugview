import Foundation
import MetricKit
import OSLog
import PlugviewCore

/// Local crash evidence for app launches; nothing leaves the Mac (see docs/DIAGNOSTICS.md).
///
/// - State changes go to the unified log at `notice` level, which macOS keeps on disk, never one per frame.
/// - A run marker tells the next launch that this run did not quit normally, and what it did last.
/// - MetricKit crash and hang reports, which macOS hands over on a later launch, are saved as JSON.
///
/// A terminal launch only logs: no marker and no MetricKit, so the command behaves exactly as before.
@MainActor
final class Diagnostics {
    static let directory = URL.libraryDirectory.appending(path: "Logs/plugview")

    private let log = Logger(subsystem: diagnosticsSubsystem, category: "app")
    private let marker: RunMarker?
    private let crashReports = CrashReportWriter(directory: directory)

    init(launchMode: LaunchMode) {
        marker = launchMode == .app ? RunMarker(directory: Self.directory) : nil
    }

    /// Starts watching this run; returns the previous run's last event when it did not quit normally.
    func begin() -> UncleanExit? {
        log.notice("launched \(plugviewVersion, privacy: .public)")
        guard let marker else { return nil }
        MXMetricManager.shared.add(crashReports)
        let unclean = marker.begin()
        if let unclean {
            log.error("previous run ended without quitting; last event at \(unclean.lastSeen, privacy: .public): \(unclean.lastEvent, privacy: .public)")
        }
        return unclean
    }

    /// Logs a state change and keeps it as this run's last known event.
    func record(_ event: String) {
        log.notice("\(event, privacy: .public)")
        marker?.note(event)
    }

    func recordError(_ event: String) {
        log.error("\(event, privacy: .public)")
        marker?.note(event)
    }

    func end() {
        log.notice("quit")
        marker?.end()
    }
}

/// Saves MetricKit's crash and hang diagnostics to `~/Library/Logs/plugview/diagnostic-<time>.json`.
///
/// MetricKit calls it on a background queue; it keeps no state, hence `Sendable`.
final class CrashReportWriter: NSObject, MXMetricManagerSubscriber, Sendable {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let log = Logger(subsystem: diagnosticsSubsystem, category: "app")
        for payload in payloads {
            let stamp = ISO8601DateFormatter().string(from: payload.timeStampEnd).replacingOccurrences(of: ":", with: "-")
            let url = directory.appending(path: "diagnostic-\(stamp)-\(UUID().uuidString.prefix(8)).json")
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try payload.jsonRepresentation().write(to: url, options: .atomic)
                log.error("MetricKit diagnostic saved: \(url.path, privacy: .public)")
            } catch {
                log.error("could not save a MetricKit diagnostic: \(String(describing: error), privacy: .public)")
            }
        }
    }
}
