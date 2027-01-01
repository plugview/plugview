#if os(macOS)
    import AVFoundation
    import PlugviewCore
    import os

    /// Plays the card's sound later than it arrives, for a TV or projector that shows the picture late.
    ///
    /// Not thread-safe: call everything on the audio tap's queue. Only `queuedFrames` is shared, with the engine's
    /// completion callbacks.
    final class DelayedAudioPlayer {
        private let engine = AVAudioEngine()
        private let player = AVAudioPlayerNode()
        private let converter = PlaybackConverter()
        private var delayMs = 0
        private var delayQueue: DelayQueue?
        /// Frames scheduled and not heard yet, with the run they belong to: stopping the player calls back for every
        /// buffer it drops, which must not count against the next run.
        private let queued = OSAllocatedUnfairLock(initialState: (run: 0, frames: 0))

        init() {
            engine.attach(player)
        }

        func setDelay(ms: Int) {
            guard ms != delayMs else { return }
            delayMs = ms
            // The next buffer starts again with the new amount of silence.
            stop()
        }

        func setVolume(_ volume: Float) {
            player.volume = volume
        }

        func play(_ buffer: AVAudioPCMBuffer) {
            guard delayMs > 0, let playable = converter.convert(buffer) else { return }
            // Also after the output device changed: the engine stops itself then.
            if !engine.isRunning || delayQueue == nil { guard start(format: playable.format) else { return } }
            guard let delayQueue else { return }
            switch delayQueue.next(queuedFrames: queued.withLock { $0.frames }, bufferFrames: Int(playable.frameLength)) {
            case .play: schedule(playable)
            case .playAfterSilence(let bufferCount):
                if let silence = Self.silence(like: playable) { for _ in 0..<bufferCount { schedule(silence) } }
                schedule(playable)
            case .skip: break
            }
        }

        private func start(format: AVAudioFormat) -> Bool {
            stop()
            engine.connect(player, to: engine.mainMixerNode, format: format)
            do {
                try engine.start()
            } catch {
                Logger(subsystem: "app.plugview.plugview", category: "audio").error("delayed sound failed: \(String(describing: error), privacy: .public)")
                return false
            }
            player.play()
            delayQueue = DelayQueue(delayMs: delayMs, sampleRate: format.sampleRate)
            return true
        }

        private func stop() {
            queued.withLock { $0 = (run: $0.run + 1, frames: 0) }
            delayQueue = nil
            player.stop()
            engine.stop()
        }

        private func schedule(_ buffer: AVAudioPCMBuffer) {
            let frames = Int(buffer.frameLength)
            let run = queued.withLock { state in
                state.frames += frames
                return state.run
            }
            player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [queued] _ in
                queued.withLock { state in if state.run == run { state.frames -= frames } }
            }
        }

        private static func silence(like buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
            guard let silence = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return nil }
            silence.frameLength = buffer.frameLength
            for channel in UnsafeMutableAudioBufferListPointer(silence.mutableAudioBufferList) {
                if let samples = channel.mData { memset(samples, 0, Int(channel.mDataByteSize)) }
            }
            return silence
        }
    }
#endif
