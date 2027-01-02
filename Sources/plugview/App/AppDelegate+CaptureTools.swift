import AppKit
import PlugviewCapture
import PlugviewCore
import PlugviewUI
import SwiftUI

/// Picture shapes, recording and instant replay, with the settings window: app launches only. Recording and replay are
/// opt-in, so a terminal launch and the default picture path stay as they were.
extension AppDelegate: NSMenuItemValidation {
    func setUpCaptureTools() {
        if let license {
            playerOptions.proAccess = license.model.status.proAccess
            license.model.onStatusChange = { [weak self] in self?.proAccessDidChange() }
            license.model.didActivate = { [weak self] in self?.controls.toast = Toast(icon: .signal, message: localized("Pro is on. Enjoy!")) }
        }
        playerOptions.load { options in
            options.allowsRecording = settings.allowsRecording
            options.keepsReplay = settings.keepsReplay
            options.replayLength = settings.replayLength
            options.recordingQuality = settings.recordingQuality
            options.watchesSignal = settings.watchesSignal
        }
        // The window takes the shape later, in `refreshModes`: it must not exist before the saved frame is migrated.
        loadPictureChoices()
        useRecordingDirectory(settings.recordingDirectory)
        controls.replayLength = settings.replayLength
        capture.setReplayLength(settings.replayLength)
        playerOptions.onChange = { [weak self] in self?.playerOptionsDidChange() }
        playerOptions.chooseRecordingFolder = { [weak self] in self?.chooseRecordingFolder() }
        playerOptions.showRecordingFolder = { [weak self] in self?.showRecordingFolder() }
        playerOptions.openSoundPrivacySettings = {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") { NSWorkspace.shared.open(url) }
        }
        playerOptions.saveProfile = { [weak self] name in self?.saveProfile(named: name) }
        playerOptions.deleteProfile = { [weak self] profile in self?.deleteProfile(profile) }
        controls.applyProfile = { [weak self] profile in self?.applyProfile(profile) }
        controls.toggleMiniPlayer = { [weak self] in self?.windowController.toggleMiniPlayer(nil) }
        controls.openSettings = { [weak self] in self?.openSettings() }
        controls.toggleRecording = { [weak self] in self?.toggleRecording() }
        controls.showReplay = { [weak self] in self?.showReplay() }
        capture.setRecordingFinishedHandler { [weak self] outcome in
            Task { @MainActor in self?.recordingDidFinish(outcome) }
        }
    }

    func captureToolsDidStart(_ activeCapture: ActiveCapture) {
        self.activeCapture = activeCapture
        controls.canRecord = isRecorderAttached
        controls.canReplay = isReplayAttached
        playerOptions.cardDetails = [
            CardDetail(label: localized("Card"), value: activeCapture.videoName),
            CardDetail(label: localized("Mode"), value: activeCapture.mode.summary),
            CardDetail(label: localized("Sound"), value: activeCapture.audioName ?? localized("None")),
        ]
    }

    func captureToolsDidStop() {
        activeCapture = nil
        controls.canRecord = false
        controls.canReplay = false
        controls.recordingStartedAt = nil
        playerOptions.cardDetails = []
        replayWindow?.close()
    }

    // MARK: - Settings

    /// Opens the settings window, on `pane` or where the user left it.
    func openSettings(pane: SettingsPane? = nil) {
        if let pane { playerOptions.pane = pane }
        playerOptions.isSoundBlocked = Permissions.isDenied(for: .audio)
        settingsController.refreshLoginItem()
        // From the menu bar panel plugview may not be the active app.
        NSApp.activate()
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            return
        }
        let size = NSSize(width: 780, height: 640)
        let window = makeToolWindow(
            title: localized("Settings"), size: size, minSize: NSSize(width: 700, height: 400), level: windowController.window?.level ?? .normal)
        window.setContent(
            SettingsWindowView(options: playerOptions, controls: controls, menuBar: menuBar, license: license?.model) { [weak window] in
                window?.close()
            }, size: size)
        window.onClose = { [weak self] in self?.settingsWindow = nil }
        settingsWindow = window
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    /// Shows the current card's saved setup, in the window and in Settings; called whenever the current card changes.
    func loadPictureOptions() {
        guard launchMode == .app else { return }
        loadPictureChoices()
        windowController.setPicture(shownSetup)
    }

    private func loadPictureChoices() {
        let deviceID = currentDeviceID
        let setup = settings.pictureSetup(forDevice: deviceID)
        controls.expandsLimitedRange = setup.expandsLimitedRange
        playerOptions.load { options in
            options.aspect = setup.aspect
            options.cropsToShape = setup.cropsToShape
            options.usesWholePixels = setup.usesWholePixels
            options.look = setup.look
            options.lookStrength = setup.lookStrength
            options.audioDelayMs = setup.audioDelayMs
            options.pictureCardName = controls.devices.first { $0.uniqueID == deviceID }?.name
        }
        refreshProfiles()
    }

    /// What Settings and the controls show for the current card.
    private var currentSetup: PictureSetup {
        PictureSetup(
            aspect: playerOptions.aspect, cropsToShape: playerOptions.cropsToShape, usesWholePixels: playerOptions.usesWholePixels,
            look: playerOptions.look, lookStrength: playerOptions.lookStrength, expandsLimitedRange: controls.expandsLimitedRange,
            audioDelayMs: playerOptions.audioDelayMs)
    }

    private var shownSetup: PictureSetup { currentSetup.allowed(by: playerOptions.proAccess) }

    /// Saves and applies every choice as soon as it changes.
    private func playerOptionsDidChange() {
        settings.setPictureSetup(currentSetup, forDevice: currentDeviceID)
        windowController.setPicture(shownSetup)
        capture.setAudioDelay(ms: playerOptions.audioDelayMs)
        refreshProfiles()

        settings.recordingQuality = playerOptions.recordingQuality
        settings.replayLength = playerOptions.replayLength
        controls.replayLength = playerOptions.replayLength
        capture.setReplayLength(playerOptions.replayLength)

        if playerOptions.watchesSignal != settings.watchesSignal {
            settings.watchesSignal = playerOptions.watchesSignal
            if settings.watchesSignal { startSignalWatch() } else { signalMonitor.stop() }
        }
        settings.allowsRecording = playerOptions.allowsRecording
        settings.keepsReplay = playerOptions.keepsReplay
        applyCaptureTools()
    }

    /// Restarts a playing card once when recording, its quality or replay changed, as they are set up at
    /// start.
    ///
    /// A recording in progress is never cut short for it: the change waits until that ends.
    func applyCaptureTools() {
        guard launchMode == .app, case .playing(let video) = launcher.state, !isAttaching, controls.recordingStartedAt == nil,
            allowedRecordingQuality != attachedRecordingQuality || isReplayAllowed != isReplayAttached
        else { return }
        Task { await attach(video) }
    }

    // MARK: - Pro

    /// The quality to record in, or `nil` when recording is off, or is Pro and this Mac has none.
    var allowedRecordingQuality: RecordingQuality? {
        settings.allowsRecording && playerOptions.proAccess.isAllowed ? settings.recordingQuality : nil
    }

    var isReplayAllowed: Bool { settings.keepsReplay && playerOptions.proAccess.isAllowed }

    /// Turns the saved Pro choices on or off when the license changes; none of them is forgotten.
    private func proAccessDidChange() {
        guard let access = license?.model.status.proAccess, access != playerOptions.proAccess else { return }
        playerOptions.proAccess = access
        refreshProfiles()
        // Before the first picture there is nothing to change, and the window must not be made early.
        guard case .playing = launcher.state else { return }
        windowController.setPicture(shownSetup)
        applyCaptureTools()
    }

    /// Watches the playing card's signal, unless the user turned that off.
    func startSignalWatch() {
        guard let activeCapture, settings.watchesSignal else { return }
        signalMonitor.didStart(deviceName: activeCapture.videoName, hasAudio: activeCapture.audioName != nil)
    }

    // MARK: - Console profiles

    private func refreshProfiles() {
        controls.profiles = settings.profiles
        controls.activeProfileID = playerOptions.proAccess.isAllowed ? controls.profiles.first { $0.setup == currentSetup }?.id : nil
    }

    /// Gives the current card the profile's whole setup.
    private func applyProfile(_ profile: ConsoleProfile) {
        guard playerOptions.proAccess.isAllowed else {
            openSettings(pane: .pro)
            return
        }
        settings.setPictureSetup(profile.setup, forDevice: currentDeviceID)
        // Loads the setup back into Settings and the controls, and applies it.
        refreshModes()
        capture.setAudioDelay(ms: profile.setup.audioDelayMs)
        applyCaptureTools()
        if case .playing = launcher.state { controls.toast = Toast(symbol: "gamecontroller", message: profile.name) }
    }

    private func saveProfile(named name: String) {
        guard playerOptions.proAccess.isAllowed else { return }
        settings.profiles = savingProfile(named: name, setup: currentSetup, in: settings.profiles)
        refreshProfiles()
    }

    private func deleteProfile(_ profile: ConsoleProfile) {
        settings.profiles = settings.profiles.filter { $0.id != profile.id }
        refreshProfiles()
    }

    // MARK: - Recordings folder

    private func useRecordingDirectory(_ chosen: URL?) {
        let directory = chosen ?? CaptureSession.moviesDirectory
        capture.setRecordingDirectory(directory)
        playerOptions.recordingFolder = (directory.path as NSString).abbreviatingWithTildeInPath
        playerOptions.saveDestination = chosen?.lastPathComponent ?? localized("Movies")
        reloadClips()
    }

    private func chooseRecordingFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = settings.recordingDirectory ?? CaptureSession.moviesDirectory
        panel.prompt = localized("Choose")
        let choose: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            let isDefault = url.standardizedFileURL.path == CaptureSession.moviesDirectory.standardizedFileURL.path
            self.settings.recordingDirectory = isDefault ? nil : url
            self.useRecordingDirectory(self.settings.recordingDirectory)
        }
        if let settingsWindow { panel.beginSheetModal(for: settingsWindow, completionHandler: choose) } else { panel.begin(completionHandler: choose) }
    }

    private func showRecordingFolder() {
        let directory = settings.recordingDirectory ?? CaptureSession.moviesDirectory
        // The default folder is made by the first recording; before that, show an empty one.
        if settings.recordingDirectory == nil { try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
        if !NSWorkspace.shared.open(directory) { NSSound.beep() }
    }

    // MARK: - Menu

    @objc func toggleRecordingFromMenu(_ sender: Any?) {
        // A recording in progress can always be stopped.
        if allowedRecordingQuality != nil || controls.recordingStartedAt != nil { toggleRecording() } else { openProFeature(.recording) }
    }

    @objc func showReplayFromMenu(_ sender: Any?) {
        if isReplayAllowed { showReplay() } else { openProFeature(.recording) }
    }

    /// The pane that turns a Pro feature on: its own, or Pro's while it is locked.
    private func openProFeature(_ pane: SettingsPane) {
        openSettings(pane: playerOptions.proAccess.isAllowed ? pane : .pro)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(toggleRecordingFromMenu(_:)):
            menuItem.title = controls.recordingStartedAt == nil ? localized("Record") : localized("Stop recording")
            return allowedRecordingQuality == nil || controls.canRecord
        case #selector(showReplayFromMenu(_:)):
            return !isReplayAllowed || controls.canReplay
        default:
            return true
        }
    }

    // MARK: - Recording

    private func toggleRecording() {
        guard case .playing = launcher.state, !isAttaching, isRecorderAttached else { return }
        if controls.recordingStartedAt != nil {
            capture.stopRecording()
            return
        }
        // Set before starting: a recording that fails at once may report its end before the start returns.
        controls.recordingStartedAt = .now
        isRecordingFileOpen = true
        Task {
            do {
                try await capture.startRecording()
                print("Recording to \(playerOptions.recordingFolder)")
            } catch {
                controls.recordingStartedAt = nil
                isRecordingFileOpen = false
                printError("recording failed to start: \(error)")
                controls.toast = Toast(
                    symbol: "exclamationmark.triangle", message: localized("Could not record: \(localized(english: "\(error)"))"), isWarning: true)
            }
        }
    }

    private func recordingDidFinish(_ outcome: RecordingOutcome, isReplay: Bool = false) {
        if !isReplay {
            controls.recordingStartedAt = nil
            isRecordingFileOpen = false
        }
        switch outcome {
        case .savedToMovies(let url, let stoppedForStorage):
            print("Saved \(url.path)")
            let message =
                stoppedForStorage ? localized("Disk almost full: recording saved") : (isReplay ? localized("Replay saved") : localized("Recording saved"))
            controls.toast = Toast(symbol: "checkmark.circle", message: message, actionTitle: localized("Show")) { [weak self] in
                self?.openClips(showing: url)
            }
            reloadClips()
        case .savedToPhotos, .savedToFiles:
            // The iPad's destinations; the Mac never gets them.
            controls.toast = Toast(symbol: "checkmark.circle", message: localized("Saved"))
        case .failed(let reason):
            printError("recording lost: \(reason)")
            controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("Recording lost: \(localized(english: reason))"), isWarning: true)
        }
        guard !isReplay else { return }
        if isQuittingAfterRecording {
            quitNow()
        } else {
            applyCaptureTools()
            resumeLateAudio()
        }
    }

    private func resumeLateAudio() {
        Task {
            if case .playing(let video) = launcher.state { await attachLateAudio(to: video) }
        }
    }

    /// Stops a recording in progress; returns whether quitting must wait for its file (at most 10 seconds).
    func finishRecordingBeforeQuitting() -> Bool {
        guard isRecordingFileOpen else { return false }
        isQuittingAfterRecording = true
        capture.stopRecording()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            self?.quitNow()
        }
        return true
    }

    private func quitNow() {
        guard isQuittingAfterRecording else { return }
        isQuittingAfterRecording = false
        NSApp.reply(toApplicationShouldTerminate: true)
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
            rootView: ReplayView(
                url: url, saveDestination: playerOptions.saveDestination, length: settings.replayLength, onSave: { [weak self] in await self?.saveReplay() }
            ) { [weak window] in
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
        resumeLateAudio()
    }
}
