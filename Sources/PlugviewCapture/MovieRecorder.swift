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
    /// The Mac: in the recordings folder, `~/Movies/plugview` unless the user chose another.
    case savedToMovies(url: URL, stoppedForStorage: Bool)
    /// Nothing usable was written.
    case failed(reason: String)
}

public enum RecordingError: Error, CustomStringConvertible {
    /// Recording is off in settings, or nothing is playing.
    case unavailable
    case storageFull
    /// The chosen folder is gone or read-only, e.g. an external disk that was unplugged.
    case folderUnavailable

    public var description: String {
        switch self {
        case .unavailable: "recording is not available for this card"
        case .storageFull: "there is not enough free space to record"
        case .folderUnavailable: "the recordings folder is not available"
        }
    }
}

/// The movie file output and what happens to each file it finishes.
///
/// A file is never deleted until it is kept: on the iPad in Photos, or in Documents/Recordings (shown by the Files
/// app) when Photos refuses it; on the Mac in the recordings folder. `@unchecked Sendable`: `output` is touched only on
/// the capture queue; the handler and the folder are behind locks.
final class MovieRecorder: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    let output = AVCaptureMovieFileOutput()
    private let finishedHandler = OSAllocatedUnfairLock<(@Sendable (RecordingOutcome) -> Void)?>(initialState: nil)
    #if os(macOS)
        private let openFile = OSAllocatedUnfairLock<URL?>(initialState: nil)

        /// The recording being written, if any.
        var openFileURL: URL? { openFile.withLock { $0 } }

        private let folder = OSAllocatedUnfairLock(initialState: MovieRecorder.moviesDirectory)

        /// Where the next recording or replay is saved.
        var directory: URL {
            get { folder.withLock { $0 } }
            set { folder.withLock { $0 = newValue } }
        }
    #endif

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
        let directory = recordingDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard FileManager.default.isWritableFile(atPath: directory.path) else { throw RecordingError.folderUnavailable }
        let budget = Self.freeBytes(at: directory) - Self.reservedBytes
        guard budget > Self.minimumBytes else { throw RecordingError.storageFull }
        output.maxRecordedFileSize = budget
        let url = directory.appending(path: Self.fileName(at: .now))
        #if os(macOS)
            openFile.withLock { $0 = url }
        #endif
        output.startRecording(to: url, recordingDelegate: self)
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo url: URL, from connections: [AVCaptureConnection], error: (any Error)?) {
        #if os(macOS)
            openFile.withLock { $0 = nil }
        #endif
        let nsError = error.map { $0 as NSError }
        // An interruption, an unplug or the size limit still finish a playable file.
        let isPlayable = nsError.map { $0.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? false } ?? true
        let stoppedForStorage = nsError?.code == AVError.maximumFileSizeReached.rawValue
        let handler = finishedHandler.withLock { $0 }
        Task {
            let outcome =
                isPlayable
                ? await keepRecording(url, stoppedForStorage: stoppedForStorage)
                : RecordingOutcome.failed(reason: nsError?.localizedDescription ?? "unknown")
            recordingLog.notice("recording finished: \(String(describing: outcome), privacy: .public)")
            handler?(outcome)
        }
    }

    /// Where a recording is written: a temporary file on the iPad (it then moves to Photos), its final folder on the Mac.
    private var recordingDirectory: URL {
        #if os(iOS)
            URL.temporaryDirectory
        #else
            directory
        #endif
    }

    #if os(macOS)
        /// Records in HEVC at `bitRate` from now on.
        ///
        /// Call only while the session is being configured, before it runs: changing the encoder of a running session
        /// makes macOS reset the card to its default frame rate (20 fps on a UGREEN 25773), on screen too.
        func setBitRate(_ bitRate: Int, frameRate: Double) {
            guard let video = output.connection(with: .video) else { return }
            output.setOutputSettings(
                [
                    AVVideoCodecKey: AVVideoCodecType.hevc,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: bitRate,
                        // Without it the encoder plans for 30 fps and spends twice the bit rate on a 60 fps card.
                        AVVideoExpectedSourceFrameRateKey: Int(frameRate.rounded()),
                    ],
                ], for: video)
        }
    #endif

    /// External disks report no "important usage" capacity (0), so those use the plain free space.
    private static func freeBytes(at directory: URL) -> Int64 {
        let values = try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey])
        if let important = values?.volumeAvailableCapacityForImportantUsage, important > 0 { return important }
        return Int64(values?.volumeAvailableCapacity ?? 0)
    }

    /// `~/Movies/plugview`, the Mac's recordings folder until the user chooses another.
    static var moviesDirectory: URL { URL.moviesDirectory.appending(path: "plugview", directoryHint: .isDirectory) }

    /// A finished recording: the iPad moves it to Photos (or Files when Photos refuses it); the Mac wrote it in place.
    private func keepRecording(_ url: URL, stoppedForStorage: Bool) async -> RecordingOutcome {
        #if os(macOS)
            .savedToMovies(url: url, stoppedForStorage: stoppedForStorage)
        #else
            await Self.keepInPhotos(url, stoppedForStorage: stoppedForStorage)
        #endif
    }

    /// Keeps a replay's movie: Photos (or Files) on the iPad, the recordings folder on the Mac.
    func keepReplay(_ url: URL) async -> RecordingOutcome {
        #if os(macOS)
            moveToFolder(url)
        #else
            await Self.keepInPhotos(url, stoppedForStorage: false)
        #endif
    }

    #if os(macOS)
        private func moveToFolder(_ url: URL) -> RecordingOutcome {
            let directory = directory
            let destination = directory.appending(path: Self.fileName(at: .now, prefix: "replay "))
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: url, to: destination)
                return .savedToMovies(url: destination, stoppedForStorage: false)
            } catch {
                return .failed(reason: "could not move the movie to \(directory.path): \(error.localizedDescription)")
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

    /// `plugview 2026-12-05 at 19.05.12.mov`, named like the screenshots; `prefix` tells the kind (see `ClipKind`).
    static func fileName(at date: Date, prefix: String = "") -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let name = screenshotFileName(
            year: parts.year ?? 0, month: parts.month ?? 0, day: parts.day ?? 0, hour: parts.hour ?? 0, minute: parts.minute ?? 0,
            second: parts.second ?? 0)
        return "plugview " + prefix + name.dropFirst("plugview ".count).dropLast(".png".count) + ".mov"
    }
}
