import PlugviewCore
import SwiftUI

/// The iPad's settings sheet: picture shape, playback behavior, the playing card, and about, in one scroll.
///
/// The Mac shows the same rows in panes (`SettingsWindowView`). Styled like the launcher (Geist, mono section labels,
/// raised cards) rather than a system form, so it reads as part of plugview.
public struct SettingsView: View {
    @Bindable private var options: PlayerOptions
    private let onDone: () -> Void

    public init(options: PlayerOptions, onDone: @escaping () -> Void) {
        self.options = options
        self.onDone = onDone
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    SettingsSection(title: localized("PICTURE")) {
                        ShapeSettings(options: options)
                        Divider().overlay(Palette.line)
                        SettingsToggle(
                            title: localized("Fill the screen"),
                            detail: localized("Crops the edges instead of showing black bars. Double-tap the picture to switch."),
                            isOn: $options.isFilling)
                    }
                    playbackSection
                    SettingsSection(title: localized("RECORDING")) { CaptureToggles(options: options) }
                    if !options.cardDetails.isEmpty { SettingsSection(title: localized("CARD")) { CardFacts(details: options.cardDetails) } }
                    SettingsSection(title: localized("ABOUT")) { AboutRows() }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.surface)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(localized("SETTINGS")).font(BrandFonts.mono(13, .medium)).tracking(2.6).foregroundStyle(Palette.signal)
                        .shadow(color: Palette.signal.opacity(0.5), radius: 6)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(localized("Done"), action: onDone).font(BrandFonts.mono(14, .medium)).foregroundStyle(Palette.signal)
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .foregroundStyle(Palette.bone)
        .tint(Palette.signal)
        .environment(\.colorScheme, .dark)
        .presentationBackground(Palette.surface)
        .pageSizedSheet()
    }

    private var playbackSection: some View {
        SettingsSection(title: localized("PLAYBACK")) {
            SettingsToggle(
                title: localized("Play when a card is connected"), detail: localized("Starts the card you used last, or the only one."),
                isOn: $options.playsOnConnect)
            Divider().overlay(Palette.line)
            SettingsToggle(
                title: localized("Keep the screen awake"), detail: localized("The screen never dims while a card plays."), isOn: $options.keepsScreenAwake)
            Divider().overlay(Palette.line)
            SignalHelpToggle(options: options)
        }
    }
}

extension View {
    /// A tall sheet on iPad, so every section fits without scrolling; the default form sheet is small.
    @ViewBuilder fileprivate func pageSizedSheet() -> some View {
        if #available(iOS 18, macOS 15, *) {
            presentationSizing(.page)
        } else {
            self
        }
    }
}
