#if os(macOS)
    import AVFoundation
    import PlugviewCore

    /// The card's audio samples on the Mac: one tap plays them, another hands them to the instant replay while that is on.
    ///
    /// `@unchecked Sendable`: everything changes and is read only on `queue`.
    final class CardAudioTap: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
        let output = AVCaptureAudioDataOutput()
        private let queue = DispatchQueue(label: "plugview.card-audio", qos: .userInteractive)
        private var replay: ReplayBuffer?
        /// `nil` for a tap that only feeds the replay.
        private let player: CardSoundPlayer?

        init(playsSound: Bool) {
            player = playsSound ? CardSoundPlayer() : nil
            super.init()
            output.setSampleBufferDelegate(self, queue: queue)
        }

        func setReplay(_ replay: ReplayBuffer?) {
            queue.async { self.replay = replay }
        }

        /// Plays the sound this much later than it could.
        func setDelay(ms: Int) {
            queue.async { self.player?.setDelay(ms: ms) }
        }

        func setVolume(_ volume: Float) {
            queue.async { self.player?.setVolume(volume) }
        }

        func stop() {
            queue.async { self.player?.stop() }
        }

        func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
            guard let pcm = PCMConversion.pcmBuffer(from: sampleBuffer) else { return }
            replay?.appendAudio(pcm, at: sampleBuffer.presentationTimeStamp)
            player?.play(pcm)
        }
    }
#endif
