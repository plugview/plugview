import AVFoundation
import PlugviewCore
import os

#if os(iOS)
    import Photos
#endif

private let recordingLog = Logger(subsystem: "app.plugview.plugview", category: "recording")

/// How a recording ended.
public enum RecordingOutcome: Sendable, Equatable {
    /// In the photo library; `stoppedForStorage` when it ended because the iPad was nearly full.
    case savedToPhotos(stoppedForStorage: Bool)
    /// Photos refused it (no access, or an error), so the file was kept in the app's folder in Files.
    case savedToFiles(fileName: String)
    /// The Mac: in `~/Movies/plugview`.
    case savedToMovies(url: URL, stoppedForStorage: Bool)
    /// Nothing usable was written.
    case failed(reason: String)
}

public enum RecordingError: Error, CustomStringConvertible {
    /// Recording is off in settings, or nothing is playing.
    case unavailable
    case storageFull

    public var description: String {
        switch self {
        case .unavailable: "recording is not available for this card"
        case .storageFull: "there is not enough free space to record"
        }
    }
}

/// The movie file output and what happens to each file it finishes.
///
/// A file is never deleted until it is kept: on the iPad in Photos, or in Documents/Recordings (shown by the Files
/// app) when Photos refuses it; on the Mac in `~/Movies/plugview`. `@unchecked Sendable`: `output` is touched only on the capture queue; the handler is
/// behind a lock.
final class MovieRecorder: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    let output = AVCaptureMovieFileOutput()
    private let finishedHandler = OSAllocatedUnfairLock<(@Sendable (RecordingOutcome) -> Void)?>(initialState: nil)

    /// Left free for the system and other apps; recording stops on its own before it would use it.
    private static let reservedBytes: Int64 = 2_000_000_000
    /// Less room than this (about a minute of 1080p60 HEVC) and recording does not start.
    private static let minimumBytes: Int64 = 200_000_000

    func setFinishedHandler(_ handler: @escaping @Sendable (RecordingOutcome) -> Void) {
        finishedHandler.withLock { $0 = handler }
    }

    /// Call on the capture queue.
    func start() throws {
        guard output.connection(with: .video) != nil else { throw RecordingError.unavailable }
        guard !output.isRecording else { return }
        let directory = Self.recordingDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let freeBytes =
            (try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
            .volumeAvailableCapacityForImportantUsage ?? 0
        let budget = freeBytes - Self.reservedBytes
        guard budget > Self.minimumBytes else { throw RecordingError.storageFull }
        output.maxRecordedFileSize = budget
        output.startRecording(to: directory.appending(path: Self.fileName(at: .now)), recordingDelegate: self)
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo url: URL, from connections: [AVCaptureConnection], error: (any Error)?) {
        let nsError = error.map { $0 as NSError }
        // An interruption, an unplug or the size limit still finish a playable file.
        let isPlayable = nsError.map { $0.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? false } ?? true
        let stoppedForStorage = nsError?.code == AVError.maximumFileSizeReached.rawValue
        let handler = finishedHandler.withLock { $0 }
        Task {
            let outcome =
                isPlayable
                ? await Self.keep(url, stoppedForStorage: stoppedForStorage)
                : RecordingOutcome.failed(reason: nsError?.localizedDescription ?? "unknown")
            recordingLog.notice("recording finished: \(String(describing: outcome), privacy: .public)")
            handler?(outcome)
        }
    }

    /// Where a recording is written: a temporary file on the iPad (it then moves to Photos), its final folder on the Mac.
    private static var recordingDirectory: URL {
        #if os(iOS)
            URL.temporaryDirectory
        #else
            moviesDirectory
        #endif
    }

    /// `~/Movies/plugview` on the Mac.
    static var moviesDirectory: URL { URL.moviesDirectory.appending(path: "plugview", directoryHint: .isDirectory) }

    /// Keeps a finished movie: Photos (or Files when Photos refuses it) on the iPad, `~/Movies/plugview` on the Mac.
    static func keep(_ url: URL, stoppedForStorage: Bool) async -> RecordingOutcome {
        #if os(macOS)
            keepInMovies(url, stoppedForStorage: stoppedForStorage)
        #else
            await keepInPhotos(url, stoppedForStorage: stoppedForStorage)
        #endif
    }

    #if os(macOS)
        /// A recording is already there; a replay is moved there.
        private static func keepInMovies(_ url: URL, stoppedForStorage: Bool) -> RecordingOutcome {
            guard url.deletingLastPathComponent().standardizedFileURL != moviesDirectory.standardizedFileURL else {
                return .savedToMovies(url: url, stoppedForStorage: stoppedForStorage)
            }
            let destination = moviesDirectory.appending(path: url.lastPathComponent)
            do {
                try FileManager.default.createDirectory(at: moviesDirectory, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: url, to: destination)
                return .savedToMovies(url: destination, stoppedForStorage: stoppedForStorage)
            } catch {
                return .failed(reason: "could not move the movie to \(moviesDirectory.path): \(error.localizedDescription)")
            }
        }
    #else
        private static func keepInPhotos(_ url: URL, stoppedForStorage: Bool) async -> RecordingOutcome {
            do {
                guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { throw ScreenshotError.photosAccessDenied }
                try await PHPhotoLibrary.shared().performChanges {
                    let options = PHAssetResourceCreationOptions()
                    options.shouldMoveFile = true
                    PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: url, options: options)
                }
                return .savedToPhotos(stoppedForStorage: stoppedForStorage)
            } catch {
                recordingLog.error("photos refused the recording: \(String(describing: error), privacy: .public)")
                return moveToFiles(url)
            }
        }

        private static func moveToFiles(_ url: URL) -> RecordingOutcome {
            let folder = URL.documentsDirectory.appending(path: "Recordings", directoryHint: .isDirectory)
            let destination = folder.appending(path: url.lastPathComponent)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: url, to: destination)
                return .savedToFiles(fileName: destination.lastPathComponent)
            } catch {
                // The temporary file stays where it is; iPadOS clears it later, so say plainly that it was not kept.
                return .failed(reason: "could not keep the recording: \(error.localizedDescription)")
            }
        }
    #endif

    /// `plugview 2026-12-05 at 19.05.12.mov`, named like the screenshots.
    private static func fileName(at date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let name = screenshotFileName(
            year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0, hour: parts.hour ?? 0, minute: parts.minute ?? 0,
            second: parts.second ?? 0)
        return String(name.dropLast(".png".count)) + ".mov"
    }
}
