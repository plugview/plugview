#if os(iOS)
    import AVFoundation
    import Photos
    import PlugviewCore
    import os

    private let captureLog = Logger(subsystem: "app.plugview.plugview.ipad", category: "capture")

    /// Owns the AVCaptureSession on iPadOS, with the same calls as the Mac's.
    ///
    /// Video goes to an `AVCaptureVideoPreviewLayer` only, zero-copy as on the Mac. iPadOS has no
    /// `AVCaptureAudioPreviewOutput`, so the card's audio passes through an `AVAudioEngine` (see `AudioPlayback`).
    ///
    /// `@unchecked Sendable`: session state is touched only on `queue` (AVCaptureSession's documented confinement).
    public final class CaptureSession: SignalSource, @unchecked Sendable {
        public let session = AVCaptureSession()
        private let queue = DispatchQueue(label: "plugview.capture-session", qos: .userInteractive)
        private let grabber = FrameGrabber()
        private let audio = AudioPlayback()

        public init() {
            // Our AVAudioSession setup (USB input, speaker output) must not be replaced by the session's own.
            session.automaticallyConfiguresApplicationAudioSession = false
        }

        /// Starts the video device in `mode` (the best mode when `nil` or no longer offered), with the card's USB
        /// audio when `withAudio` is true; never falls back to the iPad's own microphone.
        public func start(videoID: String, mode: ModeChoice? = nil, withAudio: Bool, volume: Float) async throws -> ActiveCapture {
            try await withCheckedThrowingContinuation { continuation in
                queue.async {
                    continuation.resume(with: Result { try self.startOnQueue(videoID: videoID, mode: mode, withAudio: withAudio, volume: volume) })
                }
            }
        }

        public func stop() {
            queue.async {
                self.session.stopRunning()
                self.audio.stop()
                self.removeInputsAndOutputs()
            }
        }

        /// Adds the next frame to the photo library (asking for add-only access the first time).
        public func saveScreenshotToPhotos() async throws {
            let png = try await grabber.withNextFrame { frame in try Screenshot.pngData(of: frame) }
            guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { throw ScreenshotError.photosAccessDenied }
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
        }

        public func sampleSignal() async -> SignalSample? {
            await grabber.nextSignalSample()
        }

        /// Reads the audio connection's level meters; `nil` without card audio.
        public func audioLevel() async -> Float? {
            await withCheckedContinuation { continuation in
                queue.async {
                    let levels = self.audio.output.connections.flatMap(\.audioChannels).map(\.averagePowerLevel)
                    continuation.resume(returning: levels.max())
                }
            }
        }

        public func setVolume(_ volume: Float) {
            audio.setVolume(volume)
        }

        private func startOnQueue(videoID: String, mode choice: ModeChoice?, withAudio: Bool, volume: Float) throws -> ActiveCapture {
            guard let device = AVCaptureDevice(uniqueID: videoID) else { throw CaptureError.deviceUnavailable(id: videoID) }

            session.beginConfiguration()
            removeInputsAndOutputs()
            if session.isMultitaskingCameraAccessSupported {
                // Keeps the picture live in Stage Manager and Split View instead of interrupting it.
                session.isMultitaskingCameraAccessEnabled = true
            }
            let mode: VideoMode
            let audioName: String?
            do {
                try addInput(for: device)
                // Screenshots and the signal watch; connected for the whole session (see FrameGrabber for why).
                if session.canAddOutput(grabber.output) { session.addOutput(grabber.output) }
                // Locked until the session runs, or startRunning() resets the frame rate (see lockFormat).
                mode = try device.lockFormat(choice: choice)
                grabber.setDecodesFrames(mode.encoding == .compressed)
                audioName = withAudio ? attachCardAudio(volume: volume) : nil
            } catch {
                session.commitConfiguration()
                throw error
            }
            session.commitConfiguration()
            session.startRunning()
            device.unlockForConfiguration()

            let running = VideoMode(width: mode.width, height: mode.height, maxFrameRate: device.activeFrameRate, encoding: mode.encoding)
            captureLog.notice("playing \(device.localizedName, privacy: .public) at \(running.summary, privacy: .public)")
            return ActiveCapture(videoName: device.localizedName, audioName: audioName, mode: running)
        }

        /// Routes the card's USB audio into the session and returns its name; `nil` when the card has none.
        ///
        /// iPadOS exposes one audio capture device whose source follows `AVAudioSession.preferredInput`, so the card
        /// is picked as the session's USB input port rather than as its own `AVCaptureDevice`. A failure plays the
        /// picture without sound rather than failing the start.
        private func attachCardAudio(volume: Float) -> String? {
            let audioSession = AVAudioSession.sharedInstance()
            do {
                try audioSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
                try audioSession.setPreferredIOBufferDuration(0.005)
                try audioSession.setActive(true)
                guard let cardInput = audioSession.availableInputs?.first(where: { $0.portType == .usbAudio }) else {
                    captureLog.notice("no USB audio input")
                    return nil
                }
                try audioSession.setPreferredInput(cardInput)
                guard let audioDevice = AVCaptureDevice.default(for: .audio) else { return nil }
                try addInput(for: audioDevice)
                guard session.canAddOutput(audio.output) else { throw CaptureError.cannotAdd(name: "audio output") }
                session.addOutput(audio.output)
                audio.setVolume(volume)
                return cardInput.portName
            } catch {
                captureLog.error("card audio failed: \(String(describing: error), privacy: .public)")
                return nil
            }
        }

        private func addInput(for device: AVCaptureDevice) throws {
            let input: AVCaptureDeviceInput
            do {
                input = try AVCaptureDeviceInput(device: device)
            } catch {
                throw CaptureError.cannotOpen(name: device.localizedName, cause: error)
            }
            guard session.canAddInput(input) else { throw CaptureError.cannotAdd(name: device.localizedName) }
            session.addInput(input)
        }

        private func removeInputsAndOutputs() {
            for input in session.inputs { session.removeInput(input) }
            for output in session.outputs { session.removeOutput(output) }
        }
    }

    public enum ScreenshotError: Error, CustomStringConvertible {
        case photosAccessDenied

        public var description: String {
            switch self {
            case .photosAccessDenied: "plugview may not add photos (Settings › Apps › plugview › Photos)"
            }
        }
    }

    /// Plays the card's audio: capture sample buffers into an `AVAudioEngine` player node.
    ///
    /// `@unchecked Sendable`: engine, player and converter are touched only on `queue`.
    final class AudioPlayback: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
        let output = AVCaptureAudioDataOutput()
        private let queue = DispatchQueue(label: "plugview.audio", qos: .userInteractive)
        private let engine = AVAudioEngine()
        private let player = AVAudioPlayerNode()
        private var converter: AVAudioConverter?

        override init() {
            super.init()
            engine.attach(player)
            output.setSampleBufferDelegate(self, queue: queue)
        }

        func setVolume(_ volume: Float) {
            queue.async { self.player.volume = volume }
        }

        func stop() {
            queue.async {
                self.player.stop()
                self.engine.stop()
                self.converter = nil
            }
        }

        func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
            guard let pcm = Self.pcmBuffer(from: sampleBuffer), let playable = convertedForPlayback(pcm) else { return }
            if !engine.isRunning {
                engine.connect(player, to: engine.mainMixerNode, format: playable.format)
                do {
                    try engine.start()
                } catch {
                    captureLog.error("audio engine failed: \(String(describing: error), privacy: .public)")
                    return
                }
                player.play()
            }
            // shortcut: no drift control; if the card clock runs fast the queue (and the lag) grows. Add one if a
            // 10-minute session on the iPad shows growing audio lag.
            player.scheduleBuffer(playable)
        }

        private static func pcmBuffer(from sampleBuffer: CMSampleBuffer) -> AVAudioPCMBuffer? {
            guard let description = sampleBuffer.formatDescription else { return nil }
            let format = AVAudioFormat(cmAudioFormatDescription: description)
            let frames = AVAudioFrameCount(sampleBuffer.numSamples)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
            buffer.frameLength = frames
            let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList)
            return status == noErr ? buffer : nil
        }

        /// The player node takes standard (deinterleaved Float32) buffers; cards usually send interleaved Int16.
        private func convertedForPlayback(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
            guard buffer.format.commonFormat != .pcmFormatFloat32 || buffer.format.isInterleaved else { return buffer }
            guard let target = AVAudioFormat(standardFormatWithSampleRate: buffer.format.sampleRate, channels: buffer.format.channelCount) else {
                return nil
            }
            if converter?.inputFormat != buffer.format { converter = AVAudioConverter(from: buffer.format, to: target) }
            guard let converter, let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: buffer.frameLength) else { return nil }
            do {
                try converter.convert(to: converted, from: buffer)
            } catch {
                return nil
            }
            return converted
        }
    }
#endif
