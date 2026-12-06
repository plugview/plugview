import AppKit
import PlugviewCapture
import PlugviewCore
import PlugviewUI
import SwiftUI

/// Picture shapes, recording and instant replay, with their settings window: app launches only, all opt-in except
/// the shape, so a terminal launch and the default picture path stay as they were.
extension AppDelegate {
    func setUpCaptureTools() {
        playerOptions.aspect = settings.aspect
        playerOptions.allowsRecording = settings.allowsRecording
        playerOptions.keepsReplay = settings.keepsReplay
        playerOptions.showsPlaybackOptions = false
        playerOptions.saveDestination = localized("Movies")
        windowController.setAspectRatio(settings.aspect.ratio)
        controls.openSettings = { [weak self] in self?.openPlayerSettings() }
        controls.toggleRecording = { [weak self] in self?.toggleRecording() }
        controls.showReplay = { [weak self] in self?.showReplay() }
        capture.setRecordingFinishedHandler { [weak self] outcome in
            Task { @MainActor in self?.recordingDidFinish(outcome) }
        }
    }

    func captureToolsDidStart(_ activeCapture: ActiveCapture) {
        controls.canRecord = isRecorderAttached
        controls.canReplay = isReplayAttached
        playerOptions.cardDetails = [
            CardDetail(label: localized("Card"), value: activeCapture.videoName),
            CardDetail(label: localized("Mode"), value: activeCapture.mode.summary),
            CardDetail(label: localized("Sound"), value: activeCapture.audioName ?? localized("None")),
        ]
    }

    func captureToolsDidStop() {
        controls.canRecord = false
        controls.canReplay = false
        controls.recordingStartedAt = nil
        playerOptions.cardDetails = []
        replayWindow?.close()
    }

    // MARK: - Settings window

    /// View › Picture and Recording… (⌘;), also the gear in the controls.
    @objc func showPlayerSettings(_ sender: Any?) {
        openPlayerSettings()
    }

    func openPlayerSettings() {
        if let window = playerSettingsWindow {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 640), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered,
            defer: false)
        window.titlebarAppearsTransparent = true
        // Names the window for VoiceOver and the Window menu; the toolbar shows the styled title.
        window.title = localized("Settings")
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        let controller = NSHostingController(rootView: SettingsView(options: playerOptions) { [weak window] in window?.close() })
        // The scrolling content has almost no ideal height, so letting it size the window shrank it to a strip
        // with Done hidden; keep the window's own size.
        controller.sizingOptions = []
        window.contentViewController = controller
        window.setContentSize(NSSize(width: 620, height: 640))
        window.center()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.playerSettingsDidClose() }
        }
        playerSettingsWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    /// Saves the choices; recording and replay are set up at start, so a playing card restarts once to change them.
    private func playerSettingsDidClose() {
        playerSettingsWindow = nil
        settings.aspect = playerOptions.aspect
        settings.allowsRecording = playerOptions.allowsRecording
        settings.keepsReplay = playerOptions.keepsReplay
        windowController.setAspectRatio(playerOptions.aspect.ratio)
        guard case .playing(let video) = launcher.state, !isAttaching else { return }
        if playerOptions.allowsRecording != isRecorderAttached || playerOptions.keepsReplay != isReplayAttached {
            Task { await attach(video) }
        }
    }

    // MARK: - Recording

    private func toggleRecording() {
        guard case .playing = launcher.state, isRecorderAttached else { return }
        if controls.recordingStartedAt != nil {
            capture.stopRecording()
            return
        }
        Task {
            do {
                try await capture.startRecording()
                controls.recordingStartedAt = .now
                print("Recording to \(CaptureSession.moviesDirectory.path)")
            } catch {
                printError("recording failed to start: \(error)")
                controls.toast = Toast(
                    symbol: "exclamationmark.triangle", message: localized("Could not record: \(localized(english: "\(error)"))"), isWarning: true)
            }
        }
    }

    private func recordingDidFinish(_ outcome: RecordingOutcome, isReplay: Bool = false) {
        if !isReplay { controls.recordingStartedAt = nil }
        switch outcome {
        case .savedToMovies(let url, let stoppedForStorage):
            print("Saved \(url.path)")
            let message =
                stoppedForStorage
                ? localized("Disk almost full: recording saved") : (isReplay ? localized("Replay saved to Movies") : localized("Recording saved to Movies"))
            controls.toast = Toast(symbol: "checkmark.circle", message: message, actionTitle: localized("Show")) {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        case .savedToPhotos, .savedToFiles:
            // The iPad's destinations; the Mac never gets them.
            controls.toast = Toast(symbol: "checkmark.circle", message: localized("Saved"))
        case .failed(let reason):
            printError("recording lost: \(reason)")
            controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("Recording lost: \(localized(english: reason))"), isWarning: true)
        }
    }

    // MARK: - Instant replay

    private func showReplay() {
        guard case .playing = launcher.state, isReplayAttached, replayWindow == nil else { return }
        Task {
            do {
                let url = try await capture.exportReplay()
                openReplayWindow(url)
            } catch {
                printError("replay failed: \(error)")
                controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("No replay: \(localized(english: "\(error)"))"), isWarning: true)
            }
        }
    }

    private func openReplayWindow(_ url: URL) {
        replayURL = url
        // The live sound would play over the replay's.
        capture.setVolume(0)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 620), styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.title = localized("Instant replay")
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: ReplayView(url: url, saveDestination: localized("Movies"), onSave: { [weak self] in await self?.saveReplay() }) { [weak window] in
                window?.close()
            })
        window.center()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.replayWindowDidClose() }
        }
        replayWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    private func saveReplay() async {
        guard let url = replayURL else { return }
        // Saving moves the file, so it gets its own copy and the open player keeps playing.
        let copy = URL.temporaryDirectory.appending(path: "plugview replay \(UUID().uuidString.prefix(8)).mov")
        do {
            try FileManager.default.copyItem(at: url, to: copy)
        } catch {
            controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("Could not save the replay"), isWarning: true)
            return
        }
        recordingDidFinish(await capture.saveMovie(copy), isReplay: true)
    }

    private func replayWindowDidClose() {
        if let replayURL { try? FileManager.default.removeItem(at: replayURL) }
        replayURL = nil
        replayWindow = nil
        capture.setVolume(effectiveVolume)
    }
}
