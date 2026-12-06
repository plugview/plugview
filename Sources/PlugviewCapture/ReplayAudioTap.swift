#if os(macOS)
    import AVFoundation

    /// The card's audio for instant replay on the Mac, where playback itself never passes through plugview.
    ///
    /// Attached only while replay is on. `@unchecked Sendable`: `replay` changes and is read only on `queue`.
    final class ReplayAudioTap: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
        let output = AVCaptureAudioDataOutput()
        private let queue = DispatchQueue(label: "plugview.replay-audio")
        private var replay: ReplayBuffer?

        override init() {
            super.init()
            output.setSampleBufferDelegate(self, queue: queue)
        }

        func setReplay(_ replay: ReplayBuffer?) {
            queue.async { self.replay = replay }
        }

        func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
            guard let replay, let pcm = PCMConversion.pcmBuffer(from: sampleBuffer) else { return }
            replay.appendAudio(pcm, at: sampleBuffer.presentationTimeStamp)
        }
    }
#endif
