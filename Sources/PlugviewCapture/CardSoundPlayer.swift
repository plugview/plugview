#if os(macOS)
    import AVFoundation
    import PlugviewCore
    import os

    /// Plays the card's sound as soon as it arrives, or later when the user asked for a delay.
    ///
    /// It replaces `AVCaptureAudioPreviewOutput`, which let the sound out about 120 ms after the card captured it.
    /// Not thread-safe: call everything on the audio tap's queue.
    final class CardSoundPlayer {
        private let engine = AVAudioEngine()
        private let player = AVAudioPlayerNode()
        private let speed = AVAudioUnitVarispeed()
        private let converter = PlaybackConverter()
        private var delayMs = 0
        private var queue: SoundQueue?
        /// Where the sound queued so far ends, on the player's own timeline.
        private var endFrame: AVAudioFramePosition = 0

        init() {
            engine.attach(player)
            engine.attach(speed)
        }

        func setDelay(ms: Int) {
            guard ms != delayMs else { return }
            delayMs = ms
            // The next buffer starts again with the new wait.
            stop()
        }

        func setVolume(_ volume: Float) {
            player.volume = volume
        }

        func play(_ buffer: AVAudioPCMBuffer) {
            guard let playable = converter.convert(buffer) else { return }
            // Also after the output device changed: the engine stops itself then.
            if !engine.isRunning || queue == nil { guard start(format: playable.format) else { return } }
            let now = playedFrames
            switch queue?.next(waitingFrames: Int(endFrame - now)) {
            case .play(let rate):
                speed.rate = Float(rate)
                schedule(playable, after: now)
            case .playAfterSilence(let frameCount):
                if let silence = Self.silence(frameCount: frameCount, format: playable.format) { schedule(silence, after: now) }
                schedule(playable, after: now)
            case .skip, nil: break
            }
        }

        func stop() {
            queue = nil
            endFrame = 0
            player.stop()
            engine.stop()
        }

        private func start(format: AVAudioFormat) -> Bool {
            stop()
            engine.connect(player, to: speed, format: format)
            engine.connect(speed, to: engine.mainMixerNode, format: format)
            do {
                try engine.start()
            } catch {
                Logger(subsystem: diagnosticsSubsystem, category: "audio").error(
                    "card sound failed: \(String(describing: error), privacy: .public)")
                return false
            }
            player.play()
            queue = SoundQueue(delayMs: delayMs, sampleRate: format.sampleRate)
            return true
        }

        /// How far the player has come; it keeps counting through a hole.
        private var playedFrames: AVAudioFramePosition {
            guard let rendered = player.lastRenderTime, let time = player.playerTime(forNodeTime: rendered) else { return 0 }
            return max(0, time.sampleTime)
        }

        private func schedule(_ buffer: AVAudioPCMBuffer, after now: AVAudioFramePosition) {
            endFrame = max(endFrame, now) + AVAudioFramePosition(buffer.frameLength)
            player.scheduleBuffer(buffer, completionHandler: nil)
        }

        private static func silence(frameCount: Int, format: AVAudioFormat) -> AVAudioPCMBuffer? {
            guard frameCount > 0, let silence = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return nil }
            silence.frameLength = AVAudioFrameCount(frameCount)
            for channel in UnsafeMutableAudioBufferListPointer(silence.mutableAudioBufferList) {
                if let samples = channel.mData { memset(samples, 0, Int(channel.mDataByteSize)) }
            }
            return silence
        }
    }
#endif
