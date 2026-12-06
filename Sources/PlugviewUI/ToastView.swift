import SwiftUI

/// The message at the top of the video: slides down, stays a few seconds (longer with an action), and slides away.
public struct ToastView: View {
    @Bindable private var model: ControlsModel
    @Environment(\.accessibilityReduceMotion) private var isReduceMotionOn
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

    public init(model: ControlsModel) {
        self.model = model
    }

    public var body: some View {
        ZStack {
            if let toast = model.toast {
                content(for: toast)
                    .id(toast.id)
                    .transition(isReduceMotionOn ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .task(id: toast.id) {
                        AccessibilityNotification.Announcement(toast.message).post()
                        try? await Task.sleep(for: .seconds(Self.seconds(showing: toast, isVoiceOverOn: isVoiceOverOn)))
                        if model.toast?.id == toast.id { model.toast = nil }
                    }
            }
        }
        .animation(.snappy(duration: 0.3), value: model.toast?.id)
        .environment(\.colorScheme, .dark)
        .fixedSize()
    }

    /// Long enough to read, longer with an action (much longer with VoiceOver, to reach the button); a signal toast
    /// stays until its intro has played.
    private static func seconds(showing toast: Toast, isVoiceOverOn: Bool) -> Double {
        if toast.action != nil { return isVoiceOverOn ? 20 : 6 }
        switch toast.icon {
        case .symbol: return 2.5
        case .signal: return SignalAnimation.Intro.length + 0.4
        }
    }

    private func content(for toast: Toast) -> some View {
        HStack(spacing: 10) {
            switch toast.icon {
            case .symbol(let name): Image(systemName: name).foregroundStyle(toast.isWarning ? Palette.signal : Palette.ok).accessibilityHidden(true)
            case .signal: SignalAnimation().frame(width: 26, height: 26)
            }
            Text(toast.message).font(BrandFonts.sans(13)).foregroundStyle(Palette.bone)
            if let actionTitle = toast.actionTitle, let action = toast.action {
                Button(actionTitle) {
                    model.toast = nil
                    action()
                }
                .buttonStyle(ControlButtonStyle())
                .font(BrandFonts.mono(12))
                .foregroundStyle(Palette.bone)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, toast.action == nil ? 14 : 5)
        .padding(.vertical, toast.action == nil ? 10 : 5)
        .background(.ultraThinMaterial, in: Capsule())
        .background(Palette.cathode.opacity(0.6), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.1)))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
        .padding(.top, 14)
        .padding(.horizontal, 20)
    }
}
