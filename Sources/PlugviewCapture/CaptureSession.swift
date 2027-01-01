#if os(macOS)
    import AVFoundation
    import PlugviewCore

    /// Owns the capture sessions, one for the picture and one for the sound.
    ///
    /// Video is drawn by an AVCaptureVideoPreviewLayer (frames go straight to the GPU compositor), so no frame shown
    /// ever passes through our code. The sound does, in `CardSoundPlayer`, because macOS's own audio preview output is
    /// about 100 ms slower.
    ///
    /// `@unchecked Sendable`: every touch of the mutable AVFoundation state below
    /// happens on the serial `queue`, which is the confinement Apple documents for
    /// AVCaptureSession (its start/stop calls block and must stay off the main thread).
    public final class CaptureSession: SignalSource, @unchecked Sendable {
        /// The picture, and the sound only for a recording or the instant replay.
        public let session = AVCaptureSession()
        /// The sound that is heard, apart from the picture.
        ///
        /// In one session macOS holds the picture back until its own sound output catches up: on a UGREEN 25773 the
        /// screen showed each frame about 105 ms after it arrived with the sound in the same session, and 5 to 10 ms
        /// after without it.
        public let soundSession = AVCaptureSession()
        private let queue = DispatchQueue(label: "plugview.capture-session", qos: .userInteractive)
        private let grabber = FrameGrabber()
        private let recorder = MovieRecorder()
        private let replay = ReplayBuffer()
        private let replayAudio = CardAudioTap(playsSound: false)
        private let sound = CardAudioTap(playsSound: true)

        public init() {}

        /// Starts the video device in `mode` (the best mode when `nil` or no longer offered) with its audio input.
        ///
        /// App launches only, all opt-in: `recordingQuality` attaches the movie output for the whole session,
        /// `keepsReplay` encodes every frame (and taps the audio) into the instant replay, and `audioDelayMs` plays the
        /// sound that much later. A terminal launch passes none of them.
        public func start(
            videoID: String, mode: ModeChoice? = nil, audioID: String?, volume: Float, recordingQuality: RecordingQuality? = nil, keepsReplay: Bool = false,
            audioDelayMs: Int = 0
        ) async throws -> ActiveCapture {
            try await withCheckedThrowingContinuation { continuation in
                queue.async {
                    continuation.resume(
                        with: Result {
                            try self.startOnQueue(
                                videoID: videoID, mode: mode, audioID: audioID, volume: volume, recordingQuality: recordingQuality,
                                keepsReplay: keepsReplay, audioDelayMs: audioDelayMs)
                        })
                }
            }
        }

        /// Called once per recording when it ends, on any queue.
        public func setRecordingFinishedHandler(_ handler: @escaping @Sendable (RecordingOutcome) -> Void) {
            recorder.setFinishedHandler(handler)
        }

        /// Records the card's picture and sound into the recordings folder.
        public func startRecording() async throws {
            try await withCheckedThrowingContinuation { continuation in
                queue.async { continuation.resume(with: Result { try self.recorder.start() }) }
            }
        }

        /// Where the next recording or replay is saved; a recording in progress stays where it started.
        public func setRecordingDirectory(_ directory: URL) {
            recorder.directory = directory
        }

        /// How far back instant replay goes; takes effect at once.
        public func setReplayLength(_ length: ReplayLength) {
            replay.seconds = Double(length.rawValue)
        }

        public func stopRecording() {
            queue.async { self.recorder.output.stopRecording() }
        }

        /// Writes the instant replay to a temporary movie.
        public func exportReplay() async throws -> URL {
            let url = URL.temporaryDirectory.appending(path: "plugview replay \(UUID().uuidString).mov")
            try await replay.exportMovie(to: url)
            return url
        }

        /// Moves a movie (a replay) into the recordings folder.
        public func saveMovie(_ url: URL) async -> RecordingOutcome {
            await recorder.keepReplay(url)
        }

        public static var moviesDirectory: URL { MovieRecorder.moviesDirectory }

        public func stop() {
            queue.async {
                self.recorder.output.stopRecording()
                self.setReplayTaps(isOn: false)
                self.soundSession.stopRunning()
                self.sound.stop()
                self.session.stopRunning()
                self.removeInputsAndOutputs()
            }
        }

        /// Saves the next frame as a PNG in `~/Pictures/plugview` and returns its location.
        public func saveScreenshot(expandsLimitedRange: Bool) async throws -> URL {
            try await grabber.withNextFrame { frame in try Screenshot.save(frame, expandsLimitedRange: expandsLimitedRange) }
        }

        /// One look at the signal for the signal watch: whether a frame arrives within a second, and how bright it is.
        ///
        /// Off the display path: the grabber's connection is enabled for this one frame.
        public func sampleSignal() async -> SignalSample? {
            await grabber.nextSignalSample()
        }

        /// The card audio's loudest channel right now, in dB (about -120 for digital silence); `nil` without card audio.
        ///
        /// Reads the connection's level meters, so no sample passes through plugview.
        public func audioLevel() async -> Float? {
            await withCheckedContinuation { continuation in
                queue.async {
                    let levels = self.sound.output.connections.flatMap(\.audioChannels).map(\.averagePowerLevel)
                    continuation.resume(returning: levels.max())
                }
            }
        }

        /// The `CIColorMatrix` inputs that expand limited-range video, for the preview layer's filter.
        public static var limitedRangeExpansionParameters: [String: Any] { Screenshot.colorMatrixParameters }

        public static var screenshotDirectory: URL { Screenshot.directory }

        public func setVolume(_ volume: Float) {
            sound.setVolume(volume)
        }

        /// Changes how late the sound plays; takes effect at once.
        public func setAudioDelay(ms: Int) {
            sound.setDelay(ms: ms)
        }

        /// Hands every frame to `display` on the capture queue, without a copy, or stops when `nil`.
        public func setFrameDisplay(_ display: (@Sendable (CVPixelBuffer) -> Void)?) {
            grabber.setFrameDisplay(display)
        }

        /// The recording being written, which the clips library leaves out until it is finished.
        public var openRecording: URL? { recorder.openFileURL }

        private func startOnQueue(
            videoID: String, mode: ModeChoice?, audioID: String?, volume: Float, recordingQuality: RecordingQuality?, keepsReplay: Bool,
            audioDelayMs: Int
        ) throws -> ActiveCapture {
            // A device object can outlive its unplug; configuring one that is gone raises Objective-C exceptions.
            guard let videoDevice = AVCaptureDevice(uniqueID: videoID), videoDevice.isConnected else {
                throw CaptureError.deviceUnavailable(id: videoID)
            }
            let (requested, audioName) = try configure(
                video: videoDevice, mode: mode, audioID: audioID, volume: volume, recordingQuality: recordingQuality, keepsReplay: keepsReplay,
                audioDelayMs: audioDelayMs)
            // The device is still locked from lockFormat(), which keeps the chosen frame rate through startRunning().
            session.startRunning()
            if audioName != nil { soundSession.startRunning() }
            defer { videoDevice.unlockForConfiguration() }

            let frameRate = runningFrameRate(readBack: videoDevice.activeFrameRate, requested: requested.maxFrameRate)
            let running = VideoMode(width: requested.width, height: requested.height, maxFrameRate: frameRate, encoding: requested.encoding)
            return ActiveCapture(videoName: videoDevice.localizedName, audioName: audioName, mode: running)
        }

        /// Adds the inputs and outputs; on success the video device is left locked (see `lockFormat`).
        private func configure(
            video videoDevice: AVCaptureDevice, mode choice: ModeChoice?, audioID: String?, volume: Float, recordingQuality: RecordingQuality?,
            keepsReplay: Bool,
            audioDelayMs: Int
        ) throws -> (VideoMode, audioName: String?) {
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            removeInputsAndOutputs()

            try addInput(for: videoDevice, to: session)
            // Screenshots and the signal watch; connected for the whole session (see FrameGrabber for why).
            if session.canAddOutput(grabber.output) {
                session.addOutput(grabber.output)
            }
            let mode = try videoDevice.lockFormat(choice: choice)
            grabber.setDecodesFrames(mode.encoding == .compressed)
            do {
                let audioName = try audioID.map { id in try attachSound(deviceID: id, volume: volume, delayMs: audioDelayMs) }
                if let recordingQuality { attachRecorder(quality: recordingQuality, mode: mode) }
                // After the recorder is attached, which takes the card's sound from this session.
                if let audioID, recordingQuality != nil || keepsReplay {
                    try addInput(for: try audioDevice(id: audioID), to: session)
                    if keepsReplay, session.canAddOutput(replayAudio.output) { session.addOutput(replayAudio.output) }
                }
                setReplayTaps(isOn: keepsReplay)
                return (mode, audioName)
            } catch {
                videoDevice.unlockForConfiguration()
                throw error
            }
        }

        /// Sets up the session that plays the card's sound; it starts once the picture runs.
        private func attachSound(deviceID: String, volume: Float, delayMs: Int) throws -> String {
            let device = try audioDevice(id: deviceID)
            soundSession.beginConfiguration()
            defer { soundSession.commitConfiguration() }
            try addInput(for: device, to: soundSession)
            guard soundSession.canAddOutput(sound.output) else { throw CaptureError.cannotAdd(name: "audio output") }
            soundSession.addOutput(sound.output)
            sound.setVolume(volume)
            sound.setDelay(ms: delayMs)
            requestLowLatencyAudioBuffers()
            return device.localizedName
        }

        private func audioDevice(id: String) throws -> AVCaptureDevice {
            guard let device = AVCaptureDevice(uniqueID: id), device.isConnected else { throw CaptureError.deviceUnavailable(id: id) }
            return device
        }

        /// The movie output, with macOS's own codec and bit rate unless a quality asks for another.
        private func attachRecorder(quality: RecordingQuality, mode: VideoMode) {
            guard session.canAddOutput(recorder.output) else { return }
            session.addOutput(recorder.output)
            if let bitRate = quality.bitRate(width: mode.width, height: mode.height, frameRate: mode.maxFrameRate) {
                recorder.setBitRate(bitRate, frameRate: mode.maxFrameRate)
            }
        }

        private func setReplayTaps(isOn: Bool) {
            if !isOn { replay.reset() }
            let replay = replay
            if isOn {
                grabber.setFrameTap { replay.appendVideo($0) }
                replayAudio.setReplay(replay)
            } else {
                grabber.setFrameTap(nil)
                replayAudio.setReplay(nil)
            }
        }

        private func addInput(for device: AVCaptureDevice, to session: AVCaptureSession) throws {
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
            for session in [session, soundSession] {
                for input in session.inputs { session.removeInput(input) }
                for output in session.outputs { session.removeOutput(output) }
            }
        }
    }
#endif
