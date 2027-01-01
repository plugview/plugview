#if os(macOS)
    import AVFoundation
    import PlugviewCore

    /// The card's audio samples on the Mac, for instant replay and delayed sound; normal playback never passes through
    /// plugview.
    ///
    /// Attached only while one of them is on. `@unchecked Sendable`: everything changes and is read only on `queue`.
    final class CardAudioTap: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
        let output = AVCaptureAudioDataOutput()
        private let queue = DispatchQueue(label: "plugview.card-audio", qos: .userInteractive)
        private var replay: ReplayBuffer?
        private let delayedPlayer = DelayedAudioPlayer()

        override init() {
            super.init()
            output.setSampleBufferDelegate(self, queue: queue)
        }

        func setReplay(_ replay: ReplayBuffer?) {
            queue.async { self.replay = replay }
        }

        /// Plays the sound this much later; 0 leaves playback to the capture session.
        func setDelay(ms: Int) {
            queue.async { self.delayedPlayer.setDelay(ms: ms) }
        }

        func setVolume(_ volume: Float) {
            queue.async { self.delayedPlayer.setVolume(volume) }
        }

        func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
            guard let pcm = PCMConversion.pcmBuffer(from: sampleBuffer) else { return }
            replay?.appendAudio(pcm, at: sampleBuffer.presentationTimeStamp)
            delayedPlayer.play(pcm)
        }
    }
#endif
