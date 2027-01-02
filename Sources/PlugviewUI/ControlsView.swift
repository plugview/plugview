import PlugviewCore
import SwiftUI

/// The floating bar over the video (roadmap mockup "Playing"): sound, volume, video mode, device, and full screen.
///
/// The window shows it on mouse movement and fades it out when idle, so it never covers the picture for long.
/// Every control is at least `ControlMetrics.height` tall, so it is easy to hit without aiming.
public struct ControlsView: View {
    @Bindable private var model: ControlsModel
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionOn

    public init(model: ControlsModel) {
        self.model = model
    }

    public var body: some View {
        HStack(spacing: 4) {
            muteButton
            if model.showsAudioInputMenu { audioInputMenu }
            if !model.isMiniPlayer { volume }
            screenshotButton
            if model.canReplay { replayButton }
            if model.canRecord { recordButton }
            if !model.isMiniPlayer { setupControls }
            if let toggleMiniPlayer = model.toggleMiniPlayer { miniPlayerButton(toggleMiniPlayer) }
            if model.canToggleFullScreen && !model.isMiniPlayer { fullScreenButton }
        }
        .font(BrandFonts.mono(ControlMetrics.fontSize))
        .foregroundStyle(Palette.bone)
        .padding(5)
        .panelChrome()
        .fixedSize()
    }

    private var muteButton: some View {
        Button(action: model.toggleMute) {
            Image(systemName: speakerSymbol).contentTransition(.symbolEffect(.replace)).frame(width: 18)
        }
        .buttonStyle(ControlButtonStyle())
        .help(isSilent ? localized("Unmute (M)") : localized("Mute (M)"))
        .accessibilityLabel(isSilent ? localized("Unmute") : localized("Mute"))
    }

    private var audioInputMenu: some View {
        let defaultTitle = model.defaultAudioQuery.map { "--audio " + $0 } ?? localized("Automatic")
        let selected = model.audioInputs.first { $0.uniqueID == model.audioInputID }
        return Menu {
            Button {
                model.selectAudioInput(nil)
            } label: {
                checkedLabel(defaultTitle, isChecked: model.audioInputID == nil)
            }
            Divider()
            if model.audioInputID != nil && selected == nil {
                checkedLabel(localized("Input disconnected"), isChecked: true)
            }
            ForEach(model.audioInputs, id: \.uniqueID) { input in
                Button {
                    model.selectAudioInput(input.uniqueID)
                } label: {
                    checkedLabel(input.name, isChecked: input.uniqueID == model.audioInputID)
                }
            }
        } label: {
            Image(systemName: "chevron.down").frame(width: 12)
        }
        .menuStyle(.button)
        .buttonStyle(ControlButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(!model.canChangeAudioInput)
        .help(localized("Audio input"))
        .accessibilityLabel(localized("Audio input"))
        .accessibilityValue(model.audioInputID == nil ? defaultTitle : selected?.name ?? localized("Input disconnected"))
    }

    private var volume: some View {
        HStack(spacing: 10) {
            VolumeTrack(percent: model.effectiveVolumePercent, onChange: model.setVolume)
            Text("\(model.effectiveVolumePercent)%").monospacedDigit().frame(width: ControlMetrics.fontSize * 3, alignment: .trailing)
        }
        .padding(.leading, 6)
        .padding(.trailing, 10)
    }

    private var screenshotButton: some View {
        Button(action: model.takeScreenshot) {
            Image(systemName: "camera").frame(width: 18)
        }
        .buttonStyle(ControlButtonStyle())
        .help(localized("Screenshot (S)"))
        .accessibilityLabel(localized("Screenshot"))
    }

    private var replayButton: some View {
        Button(action: model.showReplay) {
            Image(systemName: "gobackward.\(model.replayLength.rawValue)").frame(width: 18)
        }
        .buttonStyle(ControlButtonStyle())
        .help(Self.replayHelp)
        .accessibilityLabel(localized("Replay the last \(model.replayLength.rawValue) seconds"))
    }

    /// What plays and how: resolution, console profile, device, settings.
    @ViewBuilder private var setupControls: some View {
        if !model.modes.isEmpty { modeMenu }
        if !model.profiles.isEmpty { profileMenu }
        if model.devices.count > 1 { deviceMenu }
        if let openSettings = model.openSettings {
            Button(action: openSettings) {
                Image(systemName: "gearshape").frame(width: 18)
            }
            .buttonStyle(ControlButtonStyle())
            .help(localized("Settings"))
            .accessibilityLabel(localized("Settings"))
        }
    }

    private func miniPlayerButton(_ toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            Image(systemName: model.isMiniPlayer ? "pip.exit" : "pip.enter").frame(width: 18)
        }
        .buttonStyle(ControlButtonStyle())
        .help(model.isMiniPlayer ? localized("Leave mini player (⇧⌘M)") : localized("Mini player (⇧⌘M)"))
        .accessibilityLabel(model.isMiniPlayer ? localized("Leave mini player") : localized("Mini player"))
    }

    private var fullScreenButton: some View {
        Button(action: model.toggleFullScreen) {
            Image(systemName: "arrow.up.left.and.arrow.down.right").frame(width: 18)
        }
        .buttonStyle(ControlButtonStyle())
        .help(localized("Full Screen (F)"))
        .accessibilityLabel(localized("Full Screen"))
    }

    private var profileMenu: some View {
        Menu {
            ProfileMenuItems(model: model)
        } label: {
            Image(systemName: "gamecontroller").frame(width: 18)
        }
        .menuStyle(.button)
        .buttonStyle(ControlButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .help(localized("Console profile"))
        .accessibilityLabel(localized("Console profile"))
        .accessibilityValue(model.activeProfile?.name ?? "")
    }

    private var isSilent: Bool { model.effectiveVolumePercent == 0 }

    private var speakerSymbol: String {
        switch model.effectiveVolumePercent {
        case 0: "speaker.slash.fill"
        case 1..<34: "speaker.wave.1.fill"
        case 34..<67: "speaker.wave.2.fill"
        default: "speaker.wave.3.fill"
        }
    }

    private var recordButton: some View {
        Button(action: model.toggleRecording) {
            HStack(spacing: 7) {
                Image(systemName: model.recordingStartedAt == nil ? "record.circle" : "stop.fill")
                    .foregroundStyle(model.recordingStartedAt == nil ? Palette.bone : Palette.tally)
                    .frame(width: 18)
                if let startedAt = model.recordingStartedAt { RecordingTime(startedAt: startedAt) }
            }
        }
        .buttonStyle(ControlButtonStyle())
        .help(recordHelp)
        .accessibilityLabel(model.recordingStartedAt == nil ? localized("Record") : localized("Stop recording"))
    }

    // The iPad has no keys for these yet, so its tooltips name none.
    #if os(iOS)
        private static let replayHelp = localized("Instant replay")
        private var recordHelp: String { model.recordingStartedAt == nil ? localized("Record") : localized("Stop recording") }
    #else
        private static let replayHelp = localized("Instant replay (⌘B)")
        private var recordHelp: String { model.recordingStartedAt == nil ? localized("Record (⌘R)") : localized("Stop recording (⌘R)") }
    #endif

    private var modeMenu: some View {
        Button {
            model.isPickerOpen.toggle()
        } label: {
            Text(model.activeMode?.shortTitle ?? localized("Auto"))
        }
        .buttonStyle(ControlButtonStyle())
        #if os(iOS)
            // A light panel above the bar rather than the system popover, whose heavy frame hides the picture.
            .overlay(alignment: .bottom) {
                if model.isPickerOpen {
                    ModePicker(model: model) { model.isPickerOpen = false }
                    .fixedSize()
                    .offset(y: -(ControlMetrics.height + 18))
                    .transition(isReduceMotionOn ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
                }
            }
            .animation(.snappy(duration: 0.2), value: model.isPickerOpen)
        #else
            .popover(isPresented: $model.isPickerOpen, arrowEdge: .top) {
                ModePicker(model: model) { model.isPickerOpen = false }
            }
        #endif
        .help(localized("Resolution and frame rate (R)"))
        .accessibilityLabel(localized("Resolution and frame rate"))
        .accessibilityValue(model.activeMode?.title ?? localized("Automatic"))
    }

    private var deviceMenu: some View {
        Menu {
            DeviceMenuItems(model: model)
        } label: {
            Image(systemName: "cable.connector.horizontal").frame(width: 18)
        }
        .menuStyle(.button)
        .buttonStyle(ControlButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .help(localized("Capture device"))
        .accessibilityLabel(localized("Capture device"))
        .accessibilityValue(model.devices.first { $0.uniqueID == model.playingDeviceID }?.name ?? "")
    }
}

/// Every playable device, with a check on the one playing.
struct DeviceMenuItems: View {
    let model: ControlsModel

    var body: some View {
        ForEach(model.devices, id: \.uniqueID) { device in
            Button {
                model.selectDevice(device)
            } label: {
                checkedLabel(device.name, isChecked: device.uniqueID == model.playingDeviceID)
            }
        }
    }
}

/// Every saved console setup, with a check on the one in use.
struct ProfileMenuItems: View {
    let model: ControlsModel

    var body: some View {
        ForEach(model.profiles) { profile in
            Button {
                model.applyProfile(profile)
            } label: {
                checkedLabel(profile.name, isChecked: profile.id == model.activeProfileID)
            }
        }
    }
}

extension ControlsModel {
    var activeProfile: ConsoleProfile? { profiles.first { $0.id == activeProfileID } }
}

@ViewBuilder func checkedLabel(_ title: String, isChecked: Bool) -> some View {
    if isChecked { Label(title, systemImage: "checkmark") } else { Text(title) }
}

enum ControlMetrics {
    #if os(iOS)
        /// The height of every control in the bar: Apple's minimum touch target.
        static let height: CGFloat = 44
        static let fontSize: CGFloat = 14
        static let volumeWidth: CGFloat = 160
        /// Rows in the resolution panel.
        static let minimumRowHeight: CGFloat = 44
    #else
        /// The height of every control in the bar: a comfortable pointer target.
        static let height: CGFloat = 32
        static let fontSize: CGFloat = 12
        static let volumeWidth: CGFloat = 112
        static let minimumRowHeight: CGFloat = 28
    #endif
}

/// One rounded cell of the controls bar: lights up on hover and sinks a little while pressed.
struct ControlButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ControlCell(isPressed: configuration.isPressed) { configuration.label }
    }
}

private struct ControlCell<Content: View>: View {
    let isPressed: Bool
    @ViewBuilder let content: () -> Content
    @State private var isHovered = false

    var body: some View {
        content()
            .padding(.horizontal, 10)
            .frame(minWidth: ControlMetrics.height, minHeight: ControlMetrics.height)
            .background(.white.opacity(isPressed ? 0.2 : isHovered ? 0.13 : 0.06), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
            .scaleEffect(isPressed ? 0.94 : 1)
            .onHover { isHovered = $0 }
            .animation(.snappy(duration: 0.16), value: isHovered)
            .animation(.snappy(duration: 0.12), value: isPressed)
    }
}

/// The volume: click or drag anywhere on the full-height strip, not just on the thumb.
struct VolumeTrack: View {
    let percent: Int
    let onChange: (Int) -> Void
    @State private var isHovered = false
    @State private var isDragging = false

    private static let width = ControlMetrics.volumeWidth

    var body: some View {
        let isActive = isHovered || isDragging
        let knob: CGFloat = isActive ? 14 : 11
        let fraction = CGFloat(percent) / 100
        ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.16)).frame(height: isActive ? 5 : 4)
            Capsule().fill(Palette.signal).frame(width: max(knob / 2, Self.width * fraction), height: isActive ? 5 : 4)
            Circle()
                .fill(Palette.bone)
                .frame(width: knob, height: knob)
                .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
                .offset(x: fraction * (Self.width - knob))
        }
        .frame(width: Self.width, height: ControlMetrics.height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    isDragging = true
                    onChange(Int((drag.location.x / Self.width * 100).rounded()).clamped(to: 0...100))
                }
                .onEnded { _ in isDragging = false }
        )
        .onHover { isHovered = $0 }
        .animation(.snappy(duration: 0.18), value: isActive)
        .accessibilityElement()
        .accessibilityLabel(localized("Volume"))
        .accessibilityValue("\(percent)%")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onChange(min(100, percent + Tuning.volumeStepPercent))
            case .decrement: onChange(max(0, percent - Tuning.volumeStepPercent))
            @unknown default: break
            }
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
