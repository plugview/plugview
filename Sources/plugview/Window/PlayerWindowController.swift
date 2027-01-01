import AVFoundation
import AppKit
import CoreImage
import PlugviewCapture
import PlugviewCore
import PlugviewUI
import SwiftUI

enum PlayerCommand {
    case toggleMute
    case changeVolume(byPercent: Int)
    case setVolume(percent: Int)
    /// Scrolling over the controls: like the arrow keys in small steps, without a status line per step.
    case scrollVolume(byPercent: Int)
    case takeScreenshot
}

/// The single resizable window: live preview, the launcher while no video is on screen, and key shortcuts.
///
/// There is no visible title bar: the video fills the window, and the window buttons and the controls fade in
/// on mouse movement and out again when the mouse rests, so nothing covers the picture while you play.
@MainActor
final class PlayerWindowController: NSWindowController, NSWindowDelegate {
    private let playerView: PlayerView
    private var isPlaying = false
    private var entersMiniPlayerAfterFullScreen = false
    private var hideChromeTask: Task<Void, Never>?
    private let onClose: () -> Void
    private let controls: ControlsModel

    init(
        capture: CaptureSession, launcher: LauncherModel, controls: ControlsModel, onCommand: @escaping (PlayerCommand) -> Void,
        onClose: @escaping () -> Void
    ) {
        playerView = PlayerView(capture: capture, launcher: launcher, controls: controls, onCommand: onCommand)
        self.onClose = onClose
        self.controls = controls
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        // The title still names the window in Mission Control and the Window menu; it is just not drawn.
        window.title = "plugview"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        // Dark in light mode too, so the window buttons and controls match the CRT surface and the video.
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black
        window.contentView = playerView
        // Tab moves through the launcher's and the controls' buttons (with Keyboard navigation on in System Settings).
        window.autorecalculatesKeyViewLoop = true
        if UserDefaults.standard.bool(forKey: Self.keepsOnTopKey) { window.level = .floating }
        // Closed to the menu bar, the same window comes back.
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.center()
        window.setFrameAutosaveName(Self.frameName)
        super.init(window: window)
        window.delegate = self
        playerView.onMouseActivity = { [weak self] in self?.revealChrome() }
        playerView.onMouseExit = { [weak self] in self?.hideChrome() }
        playerView.onToggleFullScreen = { [weak self] in self?.toggleFullScreen() }
        // Tab from the video brings the controls up so focus can move into them.
        playerView.onTab = { [weak self] in self?.revealChrome() }
        voiceOverObservation = NSWorkspace.shared.observe(\.isVoiceOverEnabled) { [weak self] _, _ in
            Task { @MainActor in self?.hideChrome() }
        }
    }

    /// Turning VoiceOver on brings the controls up and keeps them there (`hideChrome`).
    private var voiceOverObservation: NSKeyValueObservation?

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("PlayerWindowController is created in code only")
    }

    /// The playing video's size in pixels, for Actual Size.
    private var videoPixelSize: NSSize? {
        didSet { playerView.videoPixelSize = videoPixelSize }
    }

    /// Shows the picture with a card's shape, scaling and look; the window keeps the shape while resized.
    func setPicture(_ setup: PictureSetup) {
        guard playerView.setup != setup else { return }
        playerView.setup = setup
        guard isPlaying, let videoPixelSize else { return }
        let ratio = setup.aspect.ratio ?? videoPixelSize.width / videoPixelSize.height
        window?.contentAspectRatio = NSSize(width: ratio * 1000, height: 1000)
        fitContentHeight(toAspectRatio: ratio)
    }

    /// Nobody can see the picture: the window is minimized or covered, or the screen is locked or asleep.
    ///
    /// The last two are asked for directly, because a window can still count as visible for a while after them.
    var isPictureHidden: Bool {
        if window?.occlusionState.contains(.visible) != true || CGDisplayIsAsleep(CGMainDisplayID()) != 0 { return true }
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    /// Names the window after the device, e.g. "UGREEN 25773" with "1920×1080 @ 60 fps · audio from UGREEN 25773".
    func showLiveVideo(deviceName: String, details: String, width: Int, height: Int) {
        videoPixelSize = NSSize(width: width, height: height)
        window?.title = deviceName
        window?.subtitle = details
        let ratio = playerView.setup.aspect.ratio ?? Double(width) / Double(height)
        window?.contentAspectRatio = NSSize(width: ratio * 1000, height: 1000)
        fitContentHeight(toAspectRatio: ratio)
        playerView.setLauncherVisible(false)
        isPlaying = true
        hideChrome()
    }

    /// The restored frame may come from a source with another shape; keep its width and fix its height
    /// so the video fills the window instead of showing black bars.
    private func fitContentHeight(toAspectRatio aspectRatio: Double) {
        guard let window, !window.styleMask.contains(.fullScreen), aspectRatio > 0 else { return }
        let contentRect = window.contentRect(forFrameRect: window.frame)
        let fittedHeight = (contentRect.width / aspectRatio).rounded()
        guard abs(fittedHeight - contentRect.height) >= 1 else { return }

        // Grow or shrink downward so the top edge stays where the user left it.
        let fittedRect = NSRect(x: contentRect.minX, y: contentRect.maxY - fittedHeight, width: contentRect.width, height: fittedHeight)
        window.setFrame(window.frameRect(forContentRect: fittedRect), display: true, animate: false)
    }

    func showLauncher() {
        // The launcher needs the room, and a card that comes back starts in the full window.
        leaveMiniPlayer()
        window?.title = "plugview"
        window?.subtitle = ""
        playerView.setLauncherVisible(true)
        isPlaying = false
        // Nothing to cover: the window buttons stay visible and the controls go away.
        hideChromeTask?.cancel()
        setChrome(isWindowButtonsVisible: true, isControlsVisible: false)
    }

    /// Stretches limited-range video to full range on screen (see `LimitedRangeExpansion`).
    func setExpandsLimitedRange(_ isOn: Bool) {
        playerView.setExpandsLimitedRange(isOn)
    }

    // MARK: - Window size and level (View menu)

    /// ⌘0: one video pixel per screen pixel, kept on screen.
    @objc func showActualSize(_ sender: Any?) {
        guard let window, let videoPixelSize else { return }
        let scale = window.backingScaleFactor
        resizeContent(to: NSSize(width: videoPixelSize.width / scale, height: videoPixelSize.height / scale))
    }

    @objc func zoomVideoIn(_ sender: Any?) { scaleContent(by: Self.zoomStep) }

    @objc func zoomVideoOut(_ sender: Any?) { scaleContent(by: 1 / Self.zoomStep) }

    /// ⌥⌘T: floats the window over other apps, e.g. to watch while you work; remembered.
    @objc func toggleKeepOnTop(_ sender: Any?) {
        guard let window else { return }
        // The mini player always floats; the choice is then about the full window.
        let keepsOnTop = !UserDefaults.standard.bool(forKey: Self.keepsOnTopKey)
        if !controls.isMiniPlayer { window.level = keepsOnTop ? .floating : .normal }
        UserDefaults.standard.set(keepsOnTop, forKey: Self.keepsOnTopKey)
    }

    // MARK: - Mini player

    /// The full window's frame, to return to; set while the mini player is on.
    private var frameBeforeMiniPlayer: NSRect?
    private static let miniPlayerFrameKey = "MiniPlayerFrame"
    private static let frameName = "PlayerWindow"

    /// ⇧⌘M: a small window over every app and space, or back to the full one.
    @objc func toggleMiniPlayer(_ sender: Any?) {
        if frameBeforeMiniPlayer != nil { leaveMiniPlayer() } else { enterMiniPlayer() }
    }

    private func enterMiniPlayer() {
        guard let window, isPlaying else { return }
        guard !window.styleMask.contains(.fullScreen) else {
            // macOS animates out of full screen; go on when it is done (`windowDidExitFullScreen`).
            entersMiniPlayerAfterFullScreen = true
            window.toggleFullScreen(nil)
            return
        }
        frameBeforeMiniPlayer = window.frame
        controls.isMiniPlayer = true
        // The saved full-size frame must not become the small one.
        window.setFrameAutosaveName("")
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.setFrame(miniPlayerFrame(for: window), display: true, animate: true)
    }

    private func leaveMiniPlayer() {
        guard let window, let frame = frameBeforeMiniPlayer else { return }
        UserDefaults.standard.set(NSStringFromRect(window.frame), forKey: Self.miniPlayerFrameKey)
        frameBeforeMiniPlayer = nil
        controls.isMiniPlayer = false
        window.level = UserDefaults.standard.bool(forKey: Self.keepsOnTopKey) ? .floating : .normal
        window.collectionBehavior = [.fullScreenPrimary]
        window.setFrame(frame, display: true, animate: isPlaying)
        window.setFrameAutosaveName(Self.frameName)
    }

    /// Where the mini player was left, if that is still on a screen; else the bottom right corner.
    private func miniPlayerFrame(for window: NSWindow) -> NSRect {
        let ratio = window.contentAspectRatio.width > 0 ? window.contentAspectRatio.width / window.contentAspectRatio.height : 16.0 / 9
        let saved = UserDefaults.standard.string(forKey: Self.miniPlayerFrameKey).map(NSRectFromString)
        if let saved, saved.width > 0, NSScreen.screens.contains(where: { $0.visibleFrame.contains(saved) }) {
            return NSRect(x: saved.minX, y: saved.minY, width: saved.width, height: (saved.width / ratio).rounded())
        }
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame ?? window.frame
        let size = NSSize(width: 400, height: (400 / ratio).rounded())
        return NSRect(x: screen.maxX - size.width - 20, y: screen.minY + 20, width: size.width, height: size.height)
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        guard entersMiniPlayerAfterFullScreen else { return }
        entersMiniPlayerAfterFullScreen = false
        enterMiniPlayer()
    }

    /// Full screen from the mini player starts from the full window, or it would come back small.
    func toggleFullScreen() {
        leaveMiniPlayer()
        window?.toggleFullScreen(nil)
    }

    // MARK: - Controls menu (the same keys work on the video: M, S, R, up and down arrows)

    @objc func toggleMute(_ sender: Any?) { playerView.perform(.toggleMute) }

    @objc func takeScreenshot(_ sender: Any?) { playerView.perform(.takeScreenshot) }

    @objc func volumeUp(_ sender: Any?) { playerView.perform(.changeVolume(byPercent: Tuning.volumeStepPercent)) }

    @objc func volumeDown(_ sender: Any?) { playerView.perform(.changeVolume(byPercent: -Tuning.volumeStepPercent)) }

    /// R: opens the resolution panel over the controls bar, which stays up while it is open.
    @objc func showModePicker(_ sender: Any?) {
        guard isPlaying, !controls.modes.isEmpty else { return }
        revealChrome()
        controls.isPickerOpen = true
    }

    @objc func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        // Plain keys: only while the player window itself is key, never from the menu bar panel or another window.
        case #selector(showModePicker(_:)):
            return window?.isKeyWindow == true && isPlaying && !controls.modes.isEmpty
        case #selector(toggleMute(_:)), #selector(takeScreenshot(_:)), #selector(volumeUp(_:)), #selector(volumeDown(_:)):
            return window?.isKeyWindow == true
        case #selector(toggleKeepOnTop(_:)):
            menuItem.state = UserDefaults.standard.bool(forKey: Self.keepsOnTopKey) ? .on : .off
            return true
        case #selector(toggleMiniPlayer(_:)):
            menuItem.state = controls.isMiniPlayer ? .on : .off
            return isPlaying
        case #selector(showActualSize(_:)), #selector(zoomVideoIn(_:)), #selector(zoomVideoOut(_:)):
            return isPlaying && window?.styleMask.contains(.fullScreen) == false
        default:
            return true
        }
    }

    private static let keepsOnTopKey = "KeepsWindowOnTop"
    private static let zoomStep = 1.25

    private func scaleContent(by factor: Double) {
        guard let window else { return }
        let size = window.contentRect(forFrameRect: window.frame).size
        resizeContent(to: NSSize(width: size.width * factor, height: size.height * factor))
    }

    /// Resizes around the window's center, no smaller than 320 points wide and no larger than the screen.
    private func resizeContent(to size: NSSize) {
        guard let window, let screen = window.screen ?? NSScreen.main, !window.styleMask.contains(.fullScreen), size.width > 0 else { return }
        let aspectRatio = size.height / size.width
        let maxContent = window.contentRect(forFrameRect: screen.visibleFrame).size
        let width = min(max(size.width, 320), maxContent.width, maxContent.height / aspectRatio)
        let content = NSSize(width: width.rounded(), height: (width * aspectRatio).rounded())
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: content))
        frame.origin = NSPoint(x: window.frame.midX - frame.width / 2, y: window.frame.midY - frame.height / 2)
        // Slide back onto the screen if the new size pokes out of it.
        frame.origin.x = min(max(frame.minX, screen.visibleFrame.minX), screen.visibleFrame.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, screen.visibleFrame.minY), screen.visibleFrame.maxY - frame.height)
        window.setFrame(frame, display: true, animate: true)
    }

    func windowWillClose(_ notification: Notification) {
        hideChromeTask?.cancel()
        leaveMiniPlayer()
        onClose()
    }

    func windowDidEnterFullScreen(_ notification: Notification) {
        NSCursor.setHiddenUntilMouseMoves(true)
    }

    // MARK: - Chrome over the video

    private func revealChrome() {
        guard isPlaying else { return }
        setChrome(isWindowButtonsVisible: true, isControlsVisible: true)
        hideChromeTask?.cancel()
        hideChromeTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(Tuning.controlsHideSeconds))
            } catch {
                return
            }
            self?.hideChromeUnlessHovered()
        }
    }

    private func hideChromeUnlessHovered() {
        // Keep the controls up while the pointer rests on them, e.g. before dragging the volume.
        if playerView.isMouseOverControls || controls.isPickerOpen || isChromePinned {
            revealChrome()
        } else {
            hideChrome()
        }
    }

    /// VoiceOver cannot find controls that keep disappearing, and keyboard focus must not vanish with them.
    private var isChromePinned: Bool {
        NSWorkspace.shared.isVoiceOverEnabled || playerView.hasKeyboardFocusInControls
    }

    private func hideChrome() {
        // An open resolution panel is anchored to the bar; the timer hides both once it closes.
        guard isPlaying, !controls.isPickerOpen else { return }
        if isChromePinned {
            revealChrome()
            return
        }
        hideChromeTask?.cancel()
        setChrome(isWindowButtonsVisible: false, isControlsVisible: false)
        if window?.styleMask.contains(.fullScreen) == true { NSCursor.setHiddenUntilMouseMoves(true) }
    }

    private func setChrome(isWindowButtonsVisible: Bool, isControlsVisible: Bool) {
        NSAnimationContext.runAnimationGroup { context in
            // Quick to appear when the mouse moves, unhurried to leave so it never feels like it vanished.
            context.duration = isControlsVisible ? 0.22 : 0.4
            context.timingFunction = CAMediaTimingFunction(name: isControlsVisible ? .easeOut : .easeInEaseOut)
            context.allowsImplicitAnimation = true
            // In full screen macOS shows its own title bar on hover; leave it alone.
            if window?.styleMask.contains(.fullScreen) == false {
                window?.standardWindowButton(.closeButton)?.superview?.animator().alphaValue = isWindowButtonsVisible ? 1 : 0
            }
            playerView.setControlsVisible(isControlsVisible)
        }
    }
}

/// Live video with the launcher and the controls on top, and the key shortcuts.
private final class PlayerView: NSView {
    private let previewLayer: AVCaptureVideoPreviewLayer
    private let capture: CaptureSession
    private let sharpPicture = SharpPicture()
    private let lookLayer = PictureLookLayer()
    private let launcherView: NSHostingView<LauncherView>
    private let controlsView: ControlsHostingView
    private let toastView: NSHostingView<ToastView>
    private let signalNoticeView: SignalNoticeHostingView
    private var controlsBottom: NSLayoutConstraint?
    private let onCommand: (PlayerCommand) -> Void
    var onMouseActivity: () -> Void = {}
    /// Tab pressed on the video: show the controls before focus moves.
    var onTab: () -> Void = {}
    var onMouseExit: () -> Void = {}
    var onToggleFullScreen: () -> Void = {}

    init(capture: CaptureSession, launcher: LauncherModel, controls: ControlsModel, onCommand: @escaping (PlayerCommand) -> Void) {
        self.capture = capture
        previewLayer = AVCaptureVideoPreviewLayer(session: capture.session)
        previewLayer.videoGravity = .resizeAspect
        previewLayer.backgroundColor = NSColor.black.cgColor
        launcherView = NSHostingView(rootView: LauncherView(model: launcher))
        controlsView = ControlsHostingView(rootView: ControlsView(model: controls))
        toastView = NSHostingView(rootView: ToastView(model: controls))
        signalNoticeView = SignalNoticeHostingView(rootView: SignalNoticeView(model: controls))
        signalNoticeView.controls = controls
        self.onCommand = onCommand
        super.init(frame: .zero)
        wantsLayer = true
        // Lets the preview layer take the color-range filter; it costs nothing while no filter is set.
        layerUsesCoreImageFilters = true

        // Under the launcher and the controls: it covers only the video.
        signalNoticeView.autoresizingMask = [.width, .height]
        addSubview(signalNoticeView)
        launcherView.autoresizingMask = [.width, .height]
        addSubview(launcherView)

        controlsView.translatesAutoresizingMaskIntoConstraints = false
        controlsView.alphaValue = 0
        controlsView.isHidden = true
        addSubview(controlsView)
        let controlsBottom = controlsView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.controlsHiddenInset)
        NSLayoutConstraint.activate([controlsView.centerXAnchor.constraint(equalTo: centerXAnchor), controlsBottom])
        self.controlsBottom = controlsBottom
        toastView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toastView)
        NSLayoutConstraint.activate([toastView.centerXAnchor.constraint(equalTo: centerXAnchor), toastView.topAnchor.constraint(equalTo: topAnchor)])

        controlsView.onScroll = { [weak self] steps in self?.onCommand(.scrollVolume(byPercent: steps)) }
    }

    /// The controls rise this far into place as they fade in, and sink back as they fade out.
    private static let controlsShownInset: CGFloat = 22
    private static let controlsHiddenInset: CGFloat = 10

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("PlayerView is created in code only")
    }

    /// A black backing layer with the preview layer on it, so a picture shape can letterbox it in full screen.
    ///
    /// Still zero-copy: the preview layer is the same compositor path whether it is the backing layer or its only
    /// sublayer.
    override func makeBackingLayer() -> CALayer {
        let layer = CALayer()
        layer.backgroundColor = NSColor.black.cgColor
        layer.addSublayer(previewLayer)
        layer.addSublayer(sharpPicture.layer)
        layer.addSublayer(lookLayer)
        return layer
    }

    /// The chosen shape, scaling and look.
    var setup = PictureSetup() {
        didSet {
            let isShaped = setup.aspect.ratio != nil
            // A shape squeezes the whole picture into it, or fills it and cuts off the rest.
            previewLayer.videoGravity = !isShaped ? .resizeAspect : setup.cropsToShape ? .resizeAspectFill : .resize
            previewLayer.masksToBounds = isShaped && setup.cropsToShape
            if setup.usesWholePixels != oldValue.usesWholePixels {
                sharpPicture.clear()
                let sharpPicture = sharpPicture
                if setup.usesWholePixels { capture.setFrameDisplay { sharpPicture.show($0) } } else { capture.setFrameDisplay(nil) }
            }
            needsLayout = true
        }
    }

    /// The playing video's size, which whole-number scaling and the look's place depend on.
    var videoPixelSize: NSSize? {
        didSet { needsLayout = true }
    }

    /// Where the picture goes: the largest rectangle of its shape, or the largest whole multiple of its pixels.
    private var pictureFrame: NSRect {
        guard let videoPixelSize, videoPixelSize.height > 0 else { return bounds }
        let scale = window?.backingScaleFactor ?? 1
        if setup.usesWholePixels,
            let size = wholePixelSize(
                videoWidth: Int(videoPixelSize.width), videoHeight: Int(videoPixelSize.height), aspectRatio: setup.aspect.ratio,
                availableWidth: bounds.width * scale, availableHeight: bounds.height * scale)
        {
            // On whole screen pixels, or the picture would be resampled after all.
            return NSRect(
                x: ((bounds.width * scale - size.width) / 2).rounded() / scale, y: ((bounds.height * scale - size.height) / 2).rounded() / scale,
                width: size.width / scale, height: size.height / scale)
        }
        return fittedRect(aspectRatio: setup.aspect.ratio ?? videoPixelSize.width / videoPixelSize.height, in: bounds)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    override var acceptsFirstResponder: Bool { true }

    override var mouseDownCanMoveWindow: Bool { true }

    /// Fades the launcher out to uncover the video (then hides it, so it takes no clicks), or back in.
    func setLauncherVisible(_ isVisible: Bool) {
        if isVisible {
            // Also undoes a fade-out still running (the card unplugged right after it started playing): its
            // completion then sees alpha 1 and leaves the launcher up, instead of hiding it over a black window.
            sharpPicture.clear()
            launcherView.alphaValue = 1
            launcherView.isHidden = false
            return
        }
        guard !launcherView.isHidden else { return }
        NSAnimationContext.runAnimationGroup { context in
            // Quick and front-loaded: the picture is already live underneath.
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            launcherView.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.launcherView.alphaValue == 0 else { return }
                self.launcherView.isHidden = true
            }
        }
    }

    func perform(_ command: PlayerCommand) { onCommand(command) }

    var hasKeyboardFocusInControls: Bool {
        guard !controlsView.isHidden, let focused = window?.firstResponder as? NSView else { return false }
        return focused.isDescendant(of: controlsView)
    }

    var isMouseOverControls: Bool {
        guard let window, !controlsView.isHidden else { return false }
        return controlsView.frame.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    /// Fades the controls in or out (hidden ones take no clicks); call inside an animation group.
    func setControlsVisible(_ isVisible: Bool) {
        if isVisible { controlsView.isHidden = false }
        controlsView.animator().alphaValue = isVisible ? 1 : 0
        // Reduce Motion: fade in place, without the rise and sink.
        let isInPlace = isVisible || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        controlsBottom?.animator().constant = -(isInPlace ? Self.controlsShownInset : Self.controlsHiddenInset)
        if !isVisible {
            // Hide after the fade, unless the controls were shown again meanwhile.
            NSAnimationContext.current.completionHandler = { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.controlsView.alphaValue == 0 else { return }
                    self.controlsView.isHidden = true
                }
            }
        }
    }

    func setExpandsLimitedRange(_ isOn: Bool) {
        for layer in [previewLayer, sharpPicture.layer] { layer.filters = isOn ? [Self.rangeExpansionFilter].compactMap { $0 } : nil }
    }

    private static let rangeExpansionFilter: CIFilter? = CIFilter(name: "CIColorMatrix", parameters: CaptureSession.limitedRangeExpansionParameters)

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let pictureFrame = pictureFrame
        // The card's own shape keeps the whole view, exactly as without any of this.
        previewLayer.frame = setup.aspect.ratio == nil && !setup.usesWholePixels ? bounds : pictureFrame
        sharpPicture.layer.frame = previewLayer.frame
        sharpPicture.layer.contentsGravity = previewLayer.videoGravity == .resizeAspectFill ? .resizeAspectFill : .resize
        sharpPicture.layer.isHidden = !setup.usesWholePixels
        lookLayer.show(setup.look, strength: setup.lookStrength, in: pictureFrame, scale: window?.backingScaleFactor ?? 1)
        CATransaction.commit()
        launcherView.frame = bounds
        signalNoticeView.frame = bounds
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseMoved(with event: NSEvent) { onMouseActivity() }

    override func mouseEntered(with event: NSEvent) { onMouseActivity() }

    override func mouseExited(with event: NSEvent) { onMouseExit() }

    override func keyDown(with event: NSEvent) {
        switch (event.keyCode, event.charactersIgnoringModifiers?.lowercased()) {
        case (_, "f"): onToggleFullScreen()
        case (_, "m"): onCommand(.toggleMute)
        case (_, "s"): onCommand(.takeScreenshot)
        case (_, "q"): NSApp.terminate(nil)
        case (Self.escapeKeyCode, _) where window?.styleMask.contains(.fullScreen) == true: window?.toggleFullScreen(nil)
        case (Self.tabKeyCode, _):
            onTab()
            super.keyDown(with: event)
        case (Self.upArrowKeyCode, _): onCommand(.changeVolume(byPercent: Tuning.volumeStepPercent))
        case (Self.downArrowKeyCode, _): onCommand(.changeVolume(byPercent: -Tuning.volumeStepPercent))
        default: super.keyDown(with: event)
        }
    }

    private static let tabKeyCode: UInt16 = 48
    private static let escapeKeyCode: UInt16 = 53
    private static let downArrowKeyCode: UInt16 = 125
    private static let upArrowKeyCode: UInt16 = 126
}

/// The controls bar: clicks between its buttons do not drag the window, and scrolling over it changes the volume.
private final class ControlsHostingView: NSHostingView<ControlsView> {
    /// Called with whole volume steps in percent, positive for louder.
    var onScroll: (Int) -> Void = { _ in }
    private var pendingPercent: CGFloat = 0

    override var mouseDownCanMoveWindow: Bool { false }

    override func scrollWheel(with event: NSEvent) {
        // Undo natural scrolling, so moving up on the wheel or trackpad is always louder.
        let deviceDelta = event.isDirectionInvertedFromDevice ? -event.scrollingDeltaY : event.scrollingDeltaY
        // A trackpad sends many small precise deltas; a mouse wheel sends one line per notch.
        pendingPercent += event.hasPreciseScrollingDeltas ? deviceDelta / 4 : deviceDelta * CGFloat(Tuning.volumeStepPercent) / 2
        let steps = Int(pendingPercent)
        guard steps != 0 else { return }
        pendingPercent -= CGFloat(steps)
        onScroll(steps)
    }
}

/// The signal notice layer: it covers the whole video, so it lets clicks and drags through while it shows nothing.
private final class SignalNoticeHostingView: NSHostingView<SignalNoticeView> {
    weak var controls: ControlsModel?

    override var mouseDownCanMoveWindow: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        controls?.signalNotice == nil ? nil : super.hitTest(point)
    }
}

/// The largest rectangle of `aspectRatio` centered in `bounds`.
private func fittedRect(aspectRatio: Double, in bounds: NSRect) -> NSRect {
    guard aspectRatio > 0, bounds.height > 0 else { return bounds }
    if bounds.width / bounds.height > aspectRatio {
        let width = bounds.height * aspectRatio
        return NSRect(x: bounds.midX - width / 2, y: bounds.minY, width: width, height: bounds.height)
    }
    let height = bounds.width / aspectRatio
    return NSRect(x: bounds.minX, y: bounds.midY - height / 2, width: bounds.width, height: height)
}
