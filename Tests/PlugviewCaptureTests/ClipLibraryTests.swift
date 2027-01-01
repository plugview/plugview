import AVFoundation
import Foundation
import PlugviewCore
import Testing

@testable import PlugviewCapture

@Suite struct ClipLibraryTests {
    private func makeFolder() throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "plugview clips \(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Four seconds of moving gray at 30 fps.
    private func writeMovie(to url: URL) async throws {
        let replay = ReplayBuffer(seconds: 10)
        for index in 0..<120 {
            replay.appendVideo(try ReplayBufferTests.frame(at: CMTime(value: CMTimeValue(index), timescale: 30), brightness: UInt8(index)))
        }
        try await replay.exportMovie(to: url)
    }

    @Test func listsOnlyPlugviewsFinishedFilesNewestFirst() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let old = folder.appending(path: "plugview 2026-12-05 at 19.05.12.png")
        let open = folder.appending(path: "plugview 2026-12-05 at 19.05.14.mov")
        let new = folder.appending(path: "plugview replay 2026-12-05 at 19.05.13.mov")
        for url in [old, open, new, folder.appending(path: "holiday.mov")] { try Data("x".utf8).write(to: url) }
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_000)], ofItemAtPath: old.path)
        let clips = await ClipLibrary.clips(in: [folder, folder], excluding: open)
        #expect(clips.map(\.url.lastPathComponent) == [new, old].map(\.lastPathComponent))
        #expect(clips.map(\.kind) == [.replay, .screenshot])
        #expect(await ClipLibrary.clips(in: [folder.appending(path: "missing")]).isEmpty)
    }

    @Test func trimKeepsTheOriginalAndTheChosenSeconds() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = folder.appending(path: "plugview 2026-12-05 at 19.05.12.mov")
        try await writeMovie(to: movie)
        let trimmed = try await ClipLibrary.trim(movie, to: 1...3)
        #expect(ClipKind(fileName: trimmed.lastPathComponent) == .trim)
        let clips = await ClipLibrary.clips(in: [folder])
        let seconds = Dictionary(uniqueKeysWithValues: clips.map { ($0.kind, $0.seconds ?? 0) })
        #expect(abs((seconds[.trim] ?? 0) - 2) < 0.2)
        #expect(abs((seconds[.recording] ?? 0) - 4) < 0.2)
        let clip = try #require(clips.first { $0.kind == .trim })
        #expect(await ClipLibrary.thumbnail(for: clip) != nil)
    }

    @Test func aBrokenMovieIsListedWithoutADurationAndCannotBeTrimmed() async throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "plugview 2026-12-05 at 19.05.12.mov")
        try Data("not a movie".utf8).write(to: url)
        #expect(await ClipLibrary.clips(in: [folder]).first?.seconds == nil)
        await #expect(throws: (any Error).self) { try await ClipLibrary.trim(url, to: 0...1) }
    }
}
