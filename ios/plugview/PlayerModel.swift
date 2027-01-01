import AVFoundation
import Observation
import PlugviewCapture
import PlugviewCore
import PlugviewUI
import UIKit
import os

/// App log, readable in Console.app (subsystem `app.plugview.plugview.ipad`).
let appLog = Logger(subsystem: "app.plugview.plugview.ipad", category: "app")

/// Drives the shared launcher, controls and signal watch from permissions, hot-plug and the user, like the Mac's
/// app delegate does for an app launch.
@MainActor
@Observable
final class PlayerModel {
    let launcher = LauncherModel()
    let controls = ControlsModel()
    @ObservationIgnored let capture = CaptureSession()
    let options = PlayerOptions()
    /// The settings sheet is open.
    var isShowingSettings = false
    /// The instant replay movie on screen, while the replay view is open.
    var replayURL: URL?
    @ObservationIgnored private lazy var signalMonitor = SignalMonitor(capture: capture, controls: controls)
    @ObservationIgnored private let settings = PlayerSettings()
    @ObservationIgnored private var isAudioGranted = false
    @ObservationIgnored private var isAttaching = false
    /// iPadOS paused the session (the app went to the background, or another app took the camera).
    @ObservationIgnored private var isInterrupted = false
    @ObservationIgnored private var hasCardAudio = false
    /// The playing card was started with the movie output attached (see `CaptureSession.start`).
    @ObservationIgnored private var isRecorderAttached = false
    /// The playing card was started with instant replay on.
    @ObservationIgnored private var isReplayAttached = false
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    /// The simulator shows a test pattern instead of a card (see `SimulatorDemo`).
    private(set) var isDemo = false

    init() {
        options.aspect = settings.aspect
        options.cropsToShape = settings.cropsToShape
        options.isFilling = settings.isFilling
        options.playsOnConnect = settings.playsOnConnect
        options.keepsScreenAwake = settings.keepsScreenAwake
        options.watchesSignal = settings.watchesSignal
        options.allowsRecording = settings.allowsRecording
        options.keepsReplay = settings.keepsReplay
        capture.setRecordingFinishedHandler { [weak self] outcome in
            Task { @MainActor in self?.recordingDidFinish(outcome) }
        }
    }

    var isPlaying: Bool {
        if case .playing = launcher.state { return true }
        return false
    }

    func start() async {
        configureControls()
        #if targetEnvironment(simulator)
            if let demo = SimulatorDemo.requested {
                showDemo(demo)
                return
            }
        #endif
        // First run: say what plugview needs and why before iPadOS asks.
        if !settings.hasSeenWelcome && Permissions.isUndetermined(for: .video) {
            send(.permissionRequested(.camera))
            launcher.continueToPermissions = { [weak self] in
                self?.settings.hasSeenWelcome = true
                self?.launcher.continueToPermissions = nil
                Task { await self?.requestPermissionsAndWatch() }
            }
            return
        }
        settings.hasSeenWelcome = true
        await requestPermissionsAndWatch()
    }

    private func requestPermissionsAndWatch() async {
        guard await Permissions.isGranted(for: .video) else {
            send(.permissionDenied(.camera))
            return
        }
        // A denied microphone plays silently, as on the Mac.
        isAudioGranted = await Permissions.isGranted(for: .audio)
        send(.permissionsGranted)
        observeDevicesAndSession()
        refreshDevices()
    }

    func setFilling(_ isFilling: Bool) {
        options.isFilling = isFilling
        settings.isFilling = isFilling
    }

    /// Saves what the settings sheet changed and applies what is not read live.
    func settingsDidClose() {
        settings.aspect = options.aspect
        settings.cropsToShape = options.cropsToShape
        settings.isFilling = options.isFilling
        settings.playsOnConnect = options.playsOnConnect
        settings.keepsScreenAwake = options.keepsScreenAwake
        settings.watchesSignal = options.watchesSignal
        settings.allowsRecording = options.allowsRecording
        settings.keepsReplay = options.keepsReplay
        updateScreenAwake()
        guard case .playing(let device) = launcher.state else { return }
        if options.allowsRecording != isRecorderAttached || options.keepsReplay != isReplayAttached {
            // Recording and replay are set up only at start, so the card restarts once to change them.
            Task { await attach(device) }
            return
        }
        if options.watchesSignal {
            signalMonitor.didStart(deviceName: device.name, hasAudio: hasCardAudio)
        } else {
            signalMonitor.stop()
        }
    }

    // MARK: - Devices

    private func refreshDevices() {
        let devices = preferredFirst(playableVideoDevices(from: DeviceCatalog.videoDevices(), matching: nil), preferredID: settings.preferredDeviceID)
        appLog.notice("capture devices: \(devices.map(\.name).joined(separator: ", "), privacy: .public)")
        controls.devices = devices
        if case .playing(let device) = launcher.state, !devices.contains(device) {
            capture.stop()
            send(.playbackStopped)
        }
        send(.devicesChanged(devices))
        refreshModes()
        guard case .ready(let devices) = launcher.state else { return }
        launcher.readyDetails = Dictionary(devices.map { ($0.uniqueID, readyDetails(for: $0)) }) { first, _ in first }
        launcher.play = { [weak self] device in Task { await self?.play(device, isUserChoice: true) } }
        let isAutoPlaying = options.playsOnConnect && shouldAutoPlay(devices, preferredID: settings.preferredDeviceID)
        launcher.isAutoPlayPending = isAutoPlaying
        if isAutoPlaying, let first = devices.first { Task { await play(first, isUserChoice: false) } }
    }

    private func readyDetails(for device: DeviceInfo) -> String {
        DeviceCatalog.mode(ofVideoDevice: device.uniqueID, choice: settings.modeChoice(forDevice: device.uniqueID)).map { ModeChoice($0).title } ?? ""
    }

    private func play(_ device: DeviceInfo, isUserChoice: Bool) async {
        // The card may have been unplugged, or already started, since the launcher offered it.
        guard case .ready(let devices) = launcher.state, devices.contains(device), !isAttaching else { return }
        defer {
            launcher.play = nil
            launcher.isAutoPlayPending = false
        }
        if isUserChoice { settings.preferredDeviceID = device.uniqueID }
        await attach(device)
    }

    private func attach(_ device: DeviceInfo) async {
        isAttaching = true
        defer { isAttaching = false }
        let isFreshStart = !isPlaying
        do {
            if controls.recordingStartedAt != nil { capture.stopRecording() }
            let allowsRecording = options.allowsRecording
            let keepsReplay = options.keepsReplay
            let active = try await capture.start(
                videoID: device.uniqueID, mode: settings.modeChoice(forDevice: device.uniqueID), withAudio: isAudioGranted, volume: effectiveVolume,
                allowsRecording: allowsRecording, keepsReplay: keepsReplay)
            isRecorderAttached = allowsRecording
            isReplayAttached = keepsReplay
            controls.canRecord = allowsRecording
            controls.canReplay = keepsReplay
            send(.playbackStarted(device))
            controls.playingDeviceID = device.uniqueID
            refreshModes()
            hasCardAudio = active.audioName != nil
            options.cardDetails = cardDetails(for: active)
            updateScreenAwake()
            if isFreshStart { controls.toast = Toast(icon: .signal, message: "\(active.videoName) · \(active.mode.summary)") }
            if !isAudioGranted { warnAboutMissingSound() }
            if options.watchesSignal { signalMonitor.didStart(deviceName: active.videoName, hasAudio: hasCardAudio) }
        } catch {
            appLog.error("start failed: \(String(describing: error), privacy: .public)")
            capture.stop()
            send(.playbackFailed(CaptureFailure(deviceName: device.name, reason: "\(error)")))
        }
    }

    private func switchPlayback(to device: DeviceInfo) {
        guard case .playing(let current) = launcher.state, current != device, !isAttaching else { return }
        settings.preferredDeviceID = device.uniqueID
        Task { await attach(device) }
    }

    /// The signal watch's reopen: starts the playing card again in place, as a mode change does.
    private func reopenPlayingCard(attempt: Int) async {
        guard case .playing(let device) = launcher.state, !isAttaching else { return }
        appLog.notice("no signal from \(device.name, privacy: .public), reopen attempt \(attempt)")
        await attach(device)
    }

    // MARK: - Controls

    private func configureControls() {
        controls.canToggleFullScreen = false
        controls.canExpandLimitedRange = false
        controls.volumePercent = settings.volumePercent
        controls.isMuted = settings.isMuted
        controls.setVolume = { [weak self] percent in self?.setVolume(percent) }
        controls.toggleMute = { [weak self] in self?.toggleMute() }
        controls.selectDevice = { [weak self] device in self?.switchPlayback(to: device) }
        controls.selectMode = { [weak self] choice in self?.selectMode(choice) }
        controls.takeScreenshot = { [weak self] in self?.takeScreenshot() }
        controls.openSettings = { [weak self] in self?.isShowingSettings = true }
        controls.toggleRecording = { [weak self] in self?.toggleRecording() }
        controls.showReplay = { [weak self] in self?.showReplay() }
        launcher.retry = { [weak self] in self?.refreshDevices() }
        signalMonitor.reopen = { [weak self] attempt in await self?.reopenPlayingCard(attempt: attempt) }
        signalMonitor.isStarting = { [weak self] in self.map { $0.isAttaching || $0.isInterrupted } ?? false }
    }

    private var effectiveVolume: Float { controls.isMuted ? 0 : Float(controls.volumePercent) / 100 }

    private func setVolume(_ percent: Int) {
        controls.volumePercent = percent
        controls.isMuted = false
        settings.volumePercent = percent
        settings.isMuted = false
        capture.setVolume(effectiveVolume)
    }

    private func toggleMute() {
        controls.isMuted.toggle()
        settings.isMuted = controls.isMuted
        capture.setVolume(effectiveVolume)
    }

    private func selectMode(_ choice: ModeChoice?) {
        guard let deviceID = currentDeviceID else { return }
        settings.setModeChoice(choice, forDevice: deviceID)
        refreshModes()
        if case .playing(let device) = launcher.state, !isAttaching { Task { await attach(device) } }
    }

    /// The device the mode menu is about: the one playing, or the one that would play next.
    private var currentDeviceID: String? {
        if case .playing(let device) = launcher.state { return device.uniqueID }
        return controls.devices.first?.uniqueID
    }

    private func refreshModes() {
        guard let deviceID = currentDeviceID else {
            controls.modes = []
            return
        }
        let modes = DeviceCatalog.videoModes(ofVideoDevice: deviceID)
        controls.modes = pickableModes(in: modes)
        controls.modeChoice = settings.modeChoice(forDevice: deviceID)
        controls.activeMode = modeIndex(in: modes, choice: controls.modeChoice).map { ModeChoice(modes[$0]) }
    }

    private func takeScreenshot() {
        guard isPlaying else { return }
        Task {
            do {
                try await capture.saveScreenshotToPhotos()
                controls.toast = Toast(symbol: "camera", message: localized("Saved to Photos"))
            } catch {
                appLog.error("screenshot failed: \(String(describing: error), privacy: .public)")
                controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("Could not save the screenshot"), isWarning: true)
            }
        }
    }

    private func toggleRecording() {
        guard isPlaying, isRecorderAttached else { return }
        if controls.recordingStartedAt != nil {
            capture.stopRecording()
            return
        }
        Task {
            do {
                try await capture.startRecording()
                controls.recordingStartedAt = .now
            } catch {
                appLog.error("recording failed to start: \(String(describing: error), privacy: .public)")
                controls.toast = Toast(
                    symbol: "exclamationmark.triangle", message: localized("Could not record: \(localized(english: "\(error)"))"), isWarning: true)
            }
        }
    }

    private func showReplay() {
        guard isPlaying, isReplayAttached, replayURL == nil else { return }
        Task {
            do {
                let url = try await capture.exportReplay()
                // The live sound would play over the replay's.
                capture.setVolume(0)
                replayURL = url
            } catch {
                appLog.error("replay failed: \(String(describing: error), privacy: .public)")
                controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("No replay: \(localized(english: "\(error)"))"), isWarning: true)
            }
        }
    }

    /// Saves the replay on screen; the replay view stays open so it can still be watched.
    func saveReplay() async {
        guard let url = replayURL else { return }
        // Photos moves the file, so it gets its own copy and the open player keeps playing.
        let copy = URL.temporaryDirectory.appending(path: "plugview replay \(UUID().uuidString).mov")
        do {
            try FileManager.default.copyItem(at: url, to: copy)
        } catch {
            controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("Could not save the replay"), isWarning: true)
            return
        }
        recordingDidFinish(await capture.saveMovie(copy), isReplay: true)
    }

    func closeReplay() {
        if let replayURL { try? FileManager.default.removeItem(at: replayURL) }
        replayURL = nil
        capture.setVolume(effectiveVolume)
    }

    private func recordingDidFinish(_ outcome: RecordingOutcome, isReplay: Bool = false) {
        if !isReplay { controls.recordingStartedAt = nil }
        switch outcome {
        case .savedToPhotos(let stoppedForStorage):
            let saved = isReplay ? localized("Replay saved to Photos") : localized("Recording saved to Photos")
            controls.toast = Toast(
                symbol: "checkmark.circle", message: stoppedForStorage ? localized("iPad almost full: recording saved to Photos") : saved)
        case .savedToMovies:
            // The Mac's destination; the iPad never gets it.
            controls.toast = Toast(symbol: "checkmark.circle", message: localized("Saved"))
        case .savedToFiles(let fileName):
            controls.toast = Toast(
                symbol: "folder", message: localized("Photos refused it: saved in Files › plugview › Recordings (\(fileName))"), isWarning: true)
        case .failed(let reason):
            controls.toast = Toast(symbol: "exclamationmark.triangle", message: localized("Recording lost: \(localized(english: reason))"), isWarning: true)
        }
    }

    private func warnAboutMissingSound() {
        controls.toast = Toast(
            symbol: "speaker.slash", message: localized("No sound: microphone access is off"), actionTitle: localized("Settings"), isWarning: true
        ) {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        }
    }

    // MARK: - State

    private func send(_ event: LauncherEvent) {
        launcher.state = nextLauncherState(after: launcher.state, on: event)
        if isPlaying { return }
        signalMonitor.stop()
        controls.playingDeviceID = nil
        controls.canRecord = false
        controls.canReplay = false
        if replayURL != nil { closeReplay() }
        options.cardDetails = []
        updateScreenAwake()
    }

    private func updateScreenAwake() {
        UIApplication.shared.isIdleTimerDisabled = isPlaying && options.keepsScreenAwake
    }

    private func cardDetails(for active: ActiveCapture) -> [CardDetail] {
        let encoding =
            switch active.mode.encoding {
            case .native: localized("Uncompressed (native)")
            case .converted: localized("Uncompressed (converted)")
            case .compressed: localized("Compressed")
            }
        let sound = active.audioName ?? (isAudioGranted ? localized("None from this card") : localized("Off (microphone access)"))
        return [
            CardDetail(label: localized("Card"), value: active.videoName),
            CardDetail(label: localized("Mode"), value: active.mode.summary),
            CardDetail(label: localized("Format"), value: encoding),
            CardDetail(label: localized("Sound"), value: sound),
        ]
    }

    #if targetEnvironment(simulator)
        /// The simulator has no capture devices: puts the screens in a state to look at, with a test pattern for video.
        private func showDemo(_ demo: SimulatorDemo) {
            isDemo = true
            let card = DeviceInfo(uniqueID: "demo-1", name: "UGREEN 25773", modelID: "demo", transport: .usb)
            let second = DeviceInfo(uniqueID: "demo-2", name: "USB3.0 Capture", modelID: "demo", transport: .usb)
            launcher.readyDetails = [card.uniqueID: "1920×1080 · 60 fps", second.uniqueID: "3840×2160 · 30 fps"]
            launcher.play = { _ in }
            controls.devices = [card, second]
            controls.playingDeviceID = card.uniqueID
            controls.modes = [
                ModeChoice(width: 1920, height: 1080, frameRate: 60), ModeChoice(width: 1920, height: 1080, frameRate: 30),
                ModeChoice(width: 1280, height: 720, frameRate: 60), ModeChoice(width: 1024, height: 768, frameRate: 60),
            ]
            controls.activeMode = controls.modes.first
            options.cardDetails = [
                CardDetail(label: localized("Card"), value: card.name), CardDetail(label: localized("Mode"), value: "1920×1080 @ 60 fps"),
                CardDetail(label: localized("Format"), value: localized("Uncompressed (native)")), CardDetail(label: localized("Sound"), value: "USB Audio"),
            ]
            switch demo {
            case .welcome:
                launcher.state = .permissionNeeded(.camera)
                launcher.continueToPermissions = {}
            case .ready: launcher.state = .ready([card, second])
            case .readyOne: launcher.state = .ready([card])
            case .failed: launcher.state = .failed(CaptureFailure(deviceName: card.name, reason: "the card sent no frame within a second"))
            case .denied: launcher.state = .permissionDenied(.camera)
            case .playing, .picker, .noSignal, .blackPicture, .noSound, .fill, .muted, .settings, .retro, .recording, .replay:
                launcher.state = .playing(card)
            }
            switch demo {
            case .playing: controls.toast = Toast(icon: .signal, message: "\(card.name) · 1920×1080 @ 60 fps")
            case .picker: controls.isPickerOpen = true
            case .noSignal: controls.signalNotice = .noSignal(deviceName: card.name, showsHelp: true)
            case .blackPicture: controls.signalNotice = .blackPicture
            case .noSound:
                controls.toast = Toast(symbol: "speaker.slash", message: localized("No game sound"), actionTitle: localized("Help"), isWarning: true) {}
            case .fill: options.isFilling = true
            case .muted: controls.isMuted = true
            case .settings:
                options.aspect = .standard4x3
                isShowingSettings = true
            case .replay:
                Task {
                    do {
                        appLog.notice("demo replay: encoding")
                        replayURL = try await DemoReplay.makeMovie()
                        appLog.notice("demo replay: ready")
                    } catch {
                        appLog.error("demo replay failed: \(String(describing: error), privacy: .public)")
                        controls.toast = Toast(symbol: "exclamationmark.triangle", message: "Demo replay failed: \(error)", isWarning: true)
                    }
                }
            case .recording:
                controls.canRecord = true
                controls.canReplay = true
                controls.recordingStartedAt = .now.addingTimeInterval(-74)
            case .retro: options.aspect = .standard4x3
            case .welcome, .ready, .readyOne, .failed, .denied: break
            }
        }
    #endif

    private func observeDevicesAndSession() {
        let center = NotificationCenter.default
        for name in [AVCaptureDevice.wasConnectedNotification, AVCaptureDevice.wasDisconnectedNotification] {
            observers.append(
                center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.refreshDevices() }
                })
        }
        observers.append(
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: capture.session, queue: .main) { [weak self] notification in
                let reason = (notification.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int).map(String.init) ?? "unknown"
                appLog.notice("session interrupted: reason \(reason, privacy: .public)")
                MainActor.assumeIsolated { self?.isInterrupted = true }
            })
        observers.append(
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: capture.session, queue: .main) { [weak self] _ in
                appLog.notice("session interruption ended")
                MainActor.assumeIsolated { self?.isInterrupted = false }
            })
        observers.append(
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: capture.session, queue: .main) { notification in
                let error = notification.userInfo?[AVCaptureSessionErrorKey].map { String(describing: $0) } ?? "unknown"
                appLog.error("session runtime error: \(error, privacy: .public)")
            })
    }
}
