#if os(macOS)
    import AVFoundation
    import PlugviewCore

    public enum ClipError: Error, CustomStringConvertible {
        case cannotTrim(String)

        public var description: String {
            switch self {
            case .cannotTrim(let reason): "could not trim: \(reason)"
            }
        }
    }

    /// Reads the folders plugview saves into; the files themselves are the library, so there is no index to go stale.
    public enum ClipLibrary {
        /// Every clip in `folders`, newest first, except the recording still being written.
        public static func clips(in folders: [URL], excluding openFile: URL? = nil) async -> [Clip] {
            var clips: [Clip] = []
            let keys: Set<URLResourceKey> = [.creationDateKey, .fileSizeKey, .isRegularFileKey]
            for folder in Set(folders.map(\.standardizedFileURL)) {
                let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []
                for url in files where url.standardizedFileURL != openFile?.standardizedFileURL {
                    guard let kind = ClipKind(fileName: url.lastPathComponent), let values = try? url.resourceValues(forKeys: keys),
                        values.isRegularFile == true
                    else { continue }
                    clips.append(
                        Clip(
                            url: url, kind: kind, createdAt: values.creationDate ?? .distantPast, byteCount: values.fileSize ?? 0,
                            seconds: kind == .screenshot ? nil : await seconds(of: url)))
                }
            }
            return clips.sorted { ($0.createdAt, $0.url.path) > ($1.createdAt, $1.url.path) }
        }

        /// A small picture of the clip: a screenshot itself, or a frame from a second into a movie.
        public static func thumbnail(for clip: Clip, maxPixelSize: Int = 640) async -> CGImage? {
            if clip.kind == .screenshot {
                let options =
                    [
                        kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                    ] as CFDictionary
                return CGImageSourceCreateWithURL(clip.url as CFURL, nil).flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, options) }
            }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: clip.url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
            return try? await generator.image(at: CMTime(seconds: min(1, (clip.seconds ?? 0) / 2), preferredTimescale: 600)).image
        }

        /// Saves `range` (in seconds) of a movie as a new file next to it, without encoding again; the original stays.
        public static func trim(_ url: URL, to range: ClosedRange<Double>) async throws -> URL {
            guard let export = AVAssetExportSession(asset: AVURLAsset(url: url), presetName: AVAssetExportPresetPassthrough) else {
                throw ClipError.cannotTrim("this movie cannot be exported")
            }
            let destination = url.deletingLastPathComponent().appending(path: MovieRecorder.fileName(at: .now, prefix: "clip "))
            export.outputURL = destination
            export.outputFileType = .mov
            export.timeRange = CMTimeRange(
                start: CMTime(seconds: range.lowerBound, preferredTimescale: 600), end: CMTime(seconds: range.upperBound, preferredTimescale: 600))
            await export.export()
            guard export.status == .completed else {
                try? FileManager.default.removeItem(at: destination)
                throw ClipError.cannotTrim(export.error?.localizedDescription ?? "unknown")
            }
            return destination
        }

        private static func seconds(of url: URL) async -> Double? {
            guard let duration = try? await AVURLAsset(url: url).load(.duration), duration.isNumeric else { return nil }
            return duration.seconds
        }
    }
#endif
