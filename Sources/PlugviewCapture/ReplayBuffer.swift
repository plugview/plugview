import AVFoundation
import PlugviewCore
import VideoToolbox
import os

private let replayLog = Logger(subsystem: "app.plugview.plugview", category: "replay")

public enum ReplayError: Error, CustomStringConvertible {
    /// Nothing has been kept yet (replay just turned on, or no frames arrived).
    case empty
    case cannotWrite(String)

    public var description: String {
        switch self {
        case .empty: "nothing to replay yet"
        case .cannotWrite(let reason): "could not write the replay: \(reason)"
        }
    }
}

/// Instant replay: the last `seconds` of the card, encoded to HEVC (H.264 where HEVC is missing) and kept in memory,
/// so a moment can be watched or saved after it happened.
///
/// Opt-in because it encodes every frame. Video frames are handed to the hardware encoder at once and never held;
/// audio is kept as copied PCM, so no capture buffer is retained. `@unchecked Sendable`: all state is behind `state`.
public final class ReplayBuffer: @unchecked Sendable {
    /// How much is kept; it can change while frames arrive.
    public var seconds: Double {
        get { length.withLock { $0 } }
        set { length.withLock { $0 = newValue } }
    }

    private let length: OSAllocatedUnfairLock<Double>

    private struct EncodedFrame {
        let sampleBuffer: CMSampleBuffer
        let time: Double
        let isKeyframe: Bool
    }

    private struct State {
        var encoder: VTCompressionSession?
        var encoderSize: (width: Int32, height: Int32) = (0, 0)
        var frames: [EncodedFrame] = []
        var audio: [(buffer: AVAudioPCMBuffer, time: CMTime)] = []
    }

    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    /// Bounds memory even if timestamps misbehave: a little more than `seconds` at the fastest cards' 120 fps.
    private static func maxFrames(keepingSeconds seconds: Double) -> Int { Int(seconds * 1.25) * 120 }
    private static let bitRate = 16_000_000

    public init(seconds: Double = 30) {
        length = OSAllocatedUnfairLock(initialState: seconds)
    }

    deinit {
        reset()
    }

    /// Encodes one raw frame from the card; call from the capture queue.
    public func appendVideo(_ sampleBuffer: CMSampleBuffer) {
        guard let imageBuffer = sampleBuffer.imageBuffer else { return }
        guard let encoder = encoder(for: imageBuffer) else { return }
        VTCompressionSessionEncodeFrame(
            encoder, imageBuffer: imageBuffer, presentationTimeStamp: sampleBuffer.presentationTimeStamp, duration: sampleBuffer.duration,
            frameProperties: nil, infoFlagsOut: nil
        ) { [weak self] status, _, encoded in
            guard status == noErr, let encoded else { return }
            self?.keep(encoded)
        }
    }

    /// Keeps a copy of the card's audio; call with the PCM the player already made from each capture buffer.
    public func appendAudio(_ buffer: AVAudioPCMBuffer, at time: CMTime) {
        guard let copy = Self.copy(buffer) else { return }
        state.withLockUnchecked { state in
            state.audio.append((copy, time))
            // Audio older than the oldest kept frame can never be written.
            guard let oldest = state.frames.first?.time else { return }
            state.audio.removeAll { $0.time.seconds < oldest - 0.5 }
        }
    }

    /// Forgets everything and closes the encoder (replay turned off, or a different card).
    public func reset() {
        let encoder = state.withLockUnchecked { state in
            defer { state = State() }
            return state.encoder
        }
        if let encoder { VTCompressionSessionInvalidate(encoder) }
    }

    /// Writes what is kept now (up to `seconds`, starting on a keyframe) as a movie file at `url`.
    public func exportMovie(to url: URL) async throws {
        if let encoder = state.withLockUnchecked({ $0.encoder }) {
            // Frames still inside the encoder belong to the replay too.
            VTCompressionSessionCompleteFrames(encoder, untilPresentationTimeStamp: .invalid)
        }
        let (frames, audio) = state.withLockUnchecked { ($0.frames, $0.audio) }
        guard let first = frames.first, let videoFormat = first.sampleBuffer.formatDescription else { throw ReplayError.empty }
        try? FileManager.default.removeItem(at: url)

        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        } catch {
            throw ReplayError.cannotWrite(error.localizedDescription)
        }
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: videoFormat)
        writer.add(videoInput)
        let audioSamples = audio.filter { $0.time.seconds >= first.time }.compactMap { Self.sampleBuffer(from: $0.buffer, at: $0.time) }
        var audioInput: AVAssetWriterInput?
        if let format = audio.first?.buffer.format {
            let input = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: format.sampleRate, AVNumberOfChannelsKey: format.channelCount,
                    AVEncoderBitRateKey: 192_000,
                ])
            if writer.canAdd(input) {
                writer.add(input)
                audioInput = input
            }
        }

        guard writer.startWriting() else { throw ReplayError.cannotWrite(writer.error?.localizedDescription ?? "unknown") }
        writer.startSession(atSourceTime: first.sampleBuffer.presentationTimeStamp)
        // Fed together: the writer interleaves the tracks, so it stops taking video until audio arrives.
        var feeders = [WriterFeeder(input: videoInput, samples: frames.map(\.sampleBuffer))]
        if let audioInput { feeders.append(WriterFeeder(input: audioInput, samples: audioSamples)) }
        await WriterFeeder.run(feeders)
        await writer.finishWriting()
        guard writer.status == .completed else { throw ReplayError.cannotWrite(writer.error?.localizedDescription ?? "unknown") }
        replayLog.notice("replay written: \(frames.count) frames, \(audioSamples.count) audio buffers")
    }

    // MARK: - Private

    private func keep(_ encoded: CMSampleBuffer) {
        let attachments = CMSampleBufferGetSampleAttachmentsArray(encoded, createIfNecessary: false) as? [[CFString: Any]]
        let isKeyframe = !(attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false)
        let frame = EncodedFrame(sampleBuffer: encoded, time: encoded.presentationTimeStamp.seconds, isKeyframe: isKeyframe)
        let seconds = seconds
        state.withLockUnchecked { state in
            state.frames.append(frame)
            let drop = replayFramesToDrop(timestamps: state.frames.map(\.time), isKeyframe: state.frames.map(\.isKeyframe), keepingSeconds: seconds)
            let overflow = max(0, state.frames.count - drop - Self.maxFrames(keepingSeconds: seconds))
            state.frames.removeFirst(drop + overflow)
        }
    }

    /// The encoder for this frame size, made on the first frame and again when the card changes mode.
    private func encoder(for imageBuffer: CVImageBuffer) -> VTCompressionSession? {
        let width = Int32(CVPixelBufferGetWidth(imageBuffer))
        let height = Int32(CVPixelBufferGetHeight(imageBuffer))
        let existing = state.withLockUnchecked { state -> VTCompressionSession? in
            state.encoderSize == (width, height) ? state.encoder : nil
        }
        if let existing { return existing }
        reset()
        guard let encoder = Self.makeEncoder(width: width, height: height) else { return nil }
        state.withLockUnchecked { state in
            state.encoder = encoder
            state.encoderSize = (width, height)
        }
        return encoder
    }

    private static func makeEncoder(width: Int32, height: Int32) -> VTCompressionSession? {
        for codec in [kCMVideoCodecType_HEVC, kCMVideoCodecType_H264] {
            var session: VTCompressionSession?
            let status = VTCompressionSessionCreate(
                allocator: nil, width: width, height: height, codecType: codec, encoderSpecification: nil, imageBufferAttributes: nil,
                compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
            guard status == noErr, let session else { continue }
            VTSessionSetProperty(session, key: kVTCompressionPropertyKey_RealTime, value: kCFBooleanTrue)
            // Frames come out in display order, so the ring and the writer never see reordered timestamps.
            VTSessionSetProperty(session, key: kVTCompressionPropertyKey_AllowFrameReordering, value: kCFBooleanFalse)
            // A keyframe every second: a replay can start at most a second earlier than asked.
            VTSessionSetProperty(session, key: kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, value: 1 as CFNumber)
            VTSessionSetProperty(session, key: kVTCompressionPropertyKey_AverageBitRate, value: bitRate as CFNumber)
            // The average alone is met only over minutes: a busy scene went to 35 Mb/s, all of it kept in memory.
            let bytesPerSecond = bitRate / 8 * 3 / 2
            VTSessionSetProperty(session, key: kVTCompressionPropertyKey_DataRateLimits, value: [bytesPerSecond, 1] as CFArray)
            VTCompressionSessionPrepareToEncodeFrames(session)
            return session
        }
        replayLog.error("no HEVC or H.264 encoder for \(width)×\(height)")
        return nil
    }

    private static func copy(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return nil }
        copy.frameLength = buffer.frameLength
        let source = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: buffer.audioBufferList))
        let destination = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        for (from, to) in zip(source, destination) {
            guard let fromData = from.mData, let toData = to.mData else { return nil }
            toData.copyMemory(from: fromData, byteCount: Int(min(from.mDataByteSize, to.mDataByteSize)))
        }
        return copy
    }

    /// A PCM buffer as a sample buffer the writer's AAC encoder takes.
    private static func sampleBuffer(from buffer: AVAudioPCMBuffer, at time: CMTime) -> CMSampleBuffer? {
        let formatDescription = buffer.format.formatDescription
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: CMTimeScale(buffer.format.sampleRate)), presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var sampleBuffer: CMSampleBuffer?
        guard
            CMSampleBufferCreate(
                allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil, formatDescription: formatDescription,
                sampleCount: CMItemCount(buffer.frameLength), sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleSizeEntryCount: 0,
                sampleSizeArray: nil, sampleBufferOut: &sampleBuffer) == noErr,
            let sampleBuffer,
            CMSampleBufferSetDataBufferFromAudioBufferList(
                sampleBuffer, blockBufferAllocator: nil, blockBufferMemoryAllocator: nil, flags: 0, bufferList: buffer.audioBufferList) == noErr
        else { return nil }
        return sampleBuffer
    }
}

/// Feeds one writer input until its samples run out.
///
/// `@unchecked Sendable`: the writer calls the block serially on `queue`, the only place `remaining` changes.
private final class WriterFeeder: @unchecked Sendable {
    private let input: AVAssetWriterInput
    private var remaining: ArraySlice<CMSampleBuffer>
    private let queue = DispatchQueue(label: "plugview.replay-writer")

    init(input: AVAssetWriterInput, samples: [CMSampleBuffer]) {
        self.input = input
        remaining = samples[...]
    }

    /// Starts every feeder at once and returns when all have run out of samples.
    static func run(_ feeders: [WriterFeeder]) async {
        let group = DispatchGroup()
        for feeder in feeders {
            group.enter()
            feeder.start { group.leave() }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            group.notify(queue: .global()) { continuation.resume() }
        }
    }

    private func start(onFinish: @escaping @Sendable () -> Void) {
        input.requestMediaDataWhenReady(on: queue) { [self] in
            while input.isReadyForMoreMediaData {
                guard let sample = remaining.popFirst() else {
                    input.markAsFinished()
                    onFinish()
                    return
                }
                input.append(sample)
            }
        }
    }
}
