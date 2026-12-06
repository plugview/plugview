import AVFoundation
import PlugviewCapture
import Testing

/// Runs the real encoder and writer on synthetic frames, so the replay path is checked without a card.
@Suite struct ReplayBufferTests {
    private static let frameRate: Int32 = 30

    @Test func writesTheLastSecondsWithSound() async throws {
        // Long enough that the writer must interleave both tracks (feeding them one after the other deadlocks).
        let replay = ReplayBuffer(seconds: 4)
        let audioFormat = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
        // 8 s of video and sound.
        for index in 0..<(8 * Int(Self.frameRate)) {
            let time = CMTime(value: CMTimeValue(index), timescale: Self.frameRate)
            replay.appendVideo(try Self.frame(at: time, brightness: UInt8(index % 255)))
            let samples = AVAudioFrameCount(48_000 / Int(Self.frameRate))
            let pcm = try #require(AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: samples))
            pcm.frameLength = samples
            replay.appendAudio(pcm, at: time)
        }

        let url = URL.temporaryDirectory.appending(path: "replay-test-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        try await replay.exportMovie(to: url)

        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        // At least the window, at most a keyframe interval (1 s) more, never the whole 8 s.
        #expect(duration >= 3.9)
        #expect(duration <= 5.1)
        #expect(try await !asset.loadTracks(withMediaType: .video).isEmpty)
        #expect(try await !asset.loadTracks(withMediaType: .audio).isEmpty)
    }

    @Test func refusesAnEmptyReplay() async {
        let url = URL.temporaryDirectory.appending(path: "replay-empty-\(UUID().uuidString).mov")
        await #expect(throws: ReplayError.self) { try await ReplayBuffer().exportMovie(to: url) }
    }

    private static func frame(at time: CMTime, brightness: UInt8) throws -> CMSampleBuffer {
        var pixelBuffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        try #require(CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, attributes, &pixelBuffer) == kCVReturnSuccess)
        let buffer = try #require(pixelBuffer)
        CVPixelBufferLockBaseAddress(buffer, [])
        for plane in 0..<CVPixelBufferGetPlaneCount(buffer) {
            if let base = CVPixelBufferGetBaseAddressOfPlane(buffer, plane) {
                memset(
                    base, Int32(plane == 0 ? brightness : 128), CVPixelBufferGetBytesPerRowOfPlane(buffer, plane) * CVPixelBufferGetHeightOfPlane(buffer, plane)
                )
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        var format: CMVideoFormatDescription?
        try #require(CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: buffer, formatDescriptionOut: &format) == noErr)
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: frameRate), presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        try #require(
            CMSampleBufferCreateReadyWithImageBuffer(
                allocator: nil, imageBuffer: buffer, formatDescription: try #require(format), sampleTiming: &timing, sampleBufferOut: &sample) == noErr)
        return try #require(sample)
    }
}
