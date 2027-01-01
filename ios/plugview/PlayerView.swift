import AVFoundation
import PlugviewCore
import PlugviewUI
import SwiftUI
import UIKit

/// The launcher until a card plays, then the zero-copy preview with the shared controls, toasts and signal notices.
///
/// Tap the picture to show or hide the controls (they fade out on their own), double-tap or pinch to switch
/// between fitting the picture and filling the screen. With a keyboard: M mute, S screenshot, F fill, R resolution
/// (Escape closes it), arrows volume, ⌘, settings.
struct PlayerView: View {
    @State private var model = PlayerModel()
    @State private var areControlsVisible = false
    @State private var hideTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionOn
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

    var body: some View {
        ZStack {
            if model.isPlaying {
                picture
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { setFilling(!model.options.isFilling) }
                    .onTapGesture { tapPicture() }
                    .gesture(MagnifyGesture().onEnded { value in setFilling(value.magnification > 1) })
                    .accessibilityElement()
                    .accessibilityLabel(localized("Picture from the capture card"))
                    .accessibilityHint(localized("Tap to show the controls"))
                    .accessibilityAction(named: model.options.isFilling ? localized("Fit picture") : localized("Fill screen")) {
                        setFilling(!model.options.isFilling)
                    }
                SignalNoticeView(model: model.controls)
                overlay
                keyCommands
            } else {
                LauncherView(model: model.launcher).ignoresSafeArea()
            }
        }
        .background(Color.black)
        #if targetEnvironment(simulator)
            .simulatorLandscape()
        #endif
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sheet(isPresented: $model.isShowingSettings, onDismiss: model.settingsDidClose) {
            SettingsView(options: model.options) { model.isShowingSettings = false }
        }
        .fullScreenCover(isPresented: Binding(get: { model.replayURL != nil }, set: { if !$0 { model.closeReplay() } })) {
            if let url = model.replayURL {
                ReplayView(url: url, onSave: model.saveReplay, onClose: model.closeReplay)
            }
        }
        .task { await model.start() }
        .onChange(of: model.isPlaying) { _, isPlaying in isPlaying ? showControls() : hideControls() }
        .onChange(of: model.controls.isPickerOpen) { _, isOpen in if !isOpen { showControls() } }
        .onChange(of: isVoiceOverOn) { _, isOn in if isOn && model.isPlaying { showControls() } }
    }

    /// The card's picture in the chosen shape.
    ///
    /// Its own shape fits or fills the screen; a preset shape stretches or crops the layer into a frame of that shape. Both
    /// only size the preview layer, so no frame is touched.
    @ViewBuilder private var picture: some View {
        if let ratio = model.options.aspect.ratio {
            videoSurface(gravity: model.options.cropsToShape ? .resizeAspectFill : .resize)
                .clipped()
                .aspectRatio(ratio, contentMode: model.options.isFilling ? .fill : .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .background(Color.black)
        } else {
            videoSurface(gravity: model.options.isFilling ? .resizeAspectFill : .resizeAspect)
        }
    }

    @ViewBuilder private func videoSurface(gravity: AVLayerVideoGravity) -> some View {
        #if targetEnvironment(simulator)
            if model.isDemo {
                TestPattern(gravity: gravity)
            } else {
                PreviewView(session: model.capture.session, gravity: gravity)
            }
        #else
            PreviewView(session: model.capture.session, gravity: gravity)
        #endif
    }

    private var overlay: some View {
        VStack {
            ZStack(alignment: .topLeading) {
                ToastView(model: model.controls).frame(maxWidth: .infinity)
                if let startedAt = model.controls.recordingStartedAt, !areControlsVisible {
                    RecordingBadge(startedAt: startedAt).padding(.leading, 22).transition(.opacity)
                }
            }
            Spacer()
            ControlsView(model: model.controls)
                .opacity(areControlsVisible ? 1 : 0)
                .offset(y: areControlsVisible || isReduceMotionOn ? 0 : 12)
                .allowsHitTesting(areControlsVisible)
                .accessibilityHidden(!areControlsVisible)
                // Any touch on the bar keeps it up a while longer.
                .simultaneousGesture(TapGesture().onEnded { showControls() })
        }
        .padding(.vertical, 22)
        .animation(.easeOut(duration: 0.22), value: areControlsVisible)
    }

    /// Hardware keyboard shortcuts, as on the Mac; invisible buttons so iPadOS routes the keys to them.
    private var keyCommands: some View {
        let controls = model.controls
        return ZStack {
            Button(localized("Mute")) { controls.toggleMute() }.keyboardShortcut("m", modifiers: [])
            Button(localized("Screenshot")) { controls.takeScreenshot() }.keyboardShortcut("s", modifiers: [])
            Button(localized("Fill")) { setFilling(!model.options.isFilling) }.keyboardShortcut("f", modifiers: [])
            Button(localized("Resolution")) {
                showControls()
                controls.isPickerOpen.toggle()
            }
            .keyboardShortcut("r", modifiers: [])
            Button(localized("Louder")) { controls.setVolume(min(100, controls.volumePercent + Tuning.volumeStepPercent)) }.keyboardShortcut(
                .upArrow, modifiers: [])
            Button(localized("Quieter")) { controls.setVolume(max(0, controls.volumePercent - Tuning.volumeStepPercent)) }.keyboardShortcut(
                .downArrow, modifiers: [])
            Button(localized("Settings")) { controls.openSettings?() }.keyboardShortcut(",", modifiers: .command)
            Button(localized("Close")) { controls.isPickerOpen = false }.keyboardShortcut(.cancelAction).disabled(!controls.isPickerOpen)
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tapPicture() {
        if model.controls.isPickerOpen {
            model.controls.isPickerOpen = false
            return
        }
        areControlsVisible ? hideControls() : showControls()
    }

    private func setFilling(_ isFilling: Bool) {
        withAnimation(.easeOut(duration: 0.2)) { model.setFilling(isFilling) }
    }

    private func showControls() {
        areControlsVisible = true
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(Tuning.controlsHideSeconds + 1))
            // VoiceOver users cannot find a bar that keeps disappearing.
            guard !Task.isCancelled, !model.controls.isPickerOpen, !UIAccessibility.isVoiceOverRunning else { return }
            areControlsVisible = false
        }
    }

    private func hideControls() {
        hideTask?.cancel()
        areControlsVisible = false
    }
}

/// `AVCaptureVideoPreviewLayer` as the view's own layer: frames go to the compositor and never touch app code.
private struct PreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    let gravity: AVLayerVideoGravity

    func makeUIView(context: Context) -> PreviewLayerView {
        let view = PreviewLayerView()
        view.backgroundColor = .black
        view.previewLayer?.session = session
        update(view)
        return view
    }

    func updateUIView(_ uiView: PreviewLayerView, context: Context) {
        update(uiView)
    }

    private func update(_ view: PreviewLayerView) {
        view.previewLayer?.videoGravity = gravity
        Self.disableMirroring(view.previewLayer)
    }

    /// iPadOS mirrors `.external` devices like a front camera by default; a capture card must show the picture as sent.
    private static func disableMirroring(_ previewLayer: AVCaptureVideoPreviewLayer?) {
        guard let connection = previewLayer?.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = false
    }
}

private final class PreviewLayerView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
}
