#if os(macOS)
    import OSLog
    import PlugviewCore

    private let audioLog = Logger(subsystem: diagnosticsSubsystem, category: "audio")

    /// Requests a small Core Audio buffer (`Tuning.audioBufferFrames`) on the playback device.
    ///
    /// The card's own input keeps the macOS default: with a resized input buffer, unplugging the card while it plays
    /// crashed inside Core Audio's teardown on macOS 27 (CMIOBaseUnits property listener on freed memory).
    ///
    /// Failure only costs latency, so it is reported, not thrown.
    func requestLowLatencyAudioBuffers() {
        do {
            let output = try CoreAudioDevice.defaultOutputDeviceID()
            let frames = try CoreAudioDevice.requestIOBufferFrames(Tuning.audioBufferFrames, on: output)
            // The playback route at each start: a route change mid-session shows up as a different name on the next one.
            audioLog.notice("audio output \((try? CoreAudioDevice.name(of: output)) ?? "unknown", privacy: .public), buffer \(frames) frames")
        } catch {
            audioLog.error("audio buffer request failed: \(String(describing: error), privacy: .public)")
            printError("could not shorten audio buffers, sound may lag slightly: \(error)")
        }
    }
#endif
