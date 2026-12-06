import PlugviewCore
import SwiftUI

/// The settings sheet: picture shape, playback behavior, the playing card, and about.
///
/// Styled like the launcher (Geist, mono section labels, raised cards) rather than a system form, so it reads as
/// part of plugview.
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
                    pictureSection
                    if options.showsPlaybackOptions { playbackSection }
                    recordingSection
                    if !options.cardDetails.isEmpty { cardSection }
                    aboutSection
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

    private var pictureSection: some View {
        SettingsSection(title: localized("PICTURE")) {
            VStack(alignment: .leading, spacing: 10) {
                Text(localized("Shape")).font(BrandFonts.sans(15, .semibold, relativeTo: .body))
                HStack(spacing: 8) {
                    ForEach(AspectPreset.allCases, id: \.self) { preset in
                        AspectChip(preset: preset, isSelected: options.aspect == preset) { options.aspect = preset }
                    }
                }
                Text(localized(english: options.aspect.detail)).font(BrandFonts.mono(11, relativeTo: .caption)).foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            #if os(iOS)
                Divider().overlay(Palette.line)
                SettingsToggle(
                    title: localized("Fill the screen"), detail: localized("Crops the edges instead of showing black bars. Double-tap the picture to switch."),
                    isOn: $options.isFilling)
            #endif
        }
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
            SettingsToggle(
                title: localized("Signal help"),
                detail: localized("Reconnects when the picture stops, and says what to check when the picture or sound is missing."),
                isOn: $options.watchesSignal)
        }
    }

    private var recordingSection: some View {
        SettingsSection(title: localized("RECORDING")) {
            SettingsToggle(
                title: localized("Record button"),
                detail: localized(
                    "Adds a record button to the controls. Videos go to \(options.saveDestination) with the card's sound. Off keeps the picture path as light as possible."
                ),
                isOn: $options.allowsRecording)
            Divider().overlay(Palette.line)
            SettingsToggle(
                title: localized("Instant replay"),
                detail: localized(
                    "Keeps the last 30 seconds so you can watch or save a moment after it happens. Encodes every frame while on, which uses more battery."),
                isOn: $options.keepsReplay)
        }
    }

    private var cardSection: some View {
        SettingsSection(title: localized("CARD")) {
            ForEach(Array(options.cardDetails.enumerated()), id: \.element.id) { index, detail in
                if index > 0 { Divider().overlay(Palette.line) }
                HStack {
                    Text(detail.label).font(BrandFonts.sans(15, relativeTo: .body))
                    Spacer(minLength: 12)
                    Text(detail.value).font(BrandFonts.mono(12, .medium, relativeTo: .footnote)).foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.trailing)
                }
                .padding(14)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var aboutSection: some View {
        SettingsSection(title: localized("ABOUT")) {
            HStack {
                MarkView().frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text("plugview").font(BrandFonts.mono(15, .medium, relativeTo: .body))
                    Text(localized("Version \(plugviewVersion)")).font(BrandFonts.mono(11, relativeTo: .caption)).foregroundStyle(Palette.muted)
                }
                Spacer()
            }
            .padding(14)
            .accessibilityElement(children: .combine)
            Divider().overlay(Palette.line)
            SettingsLink(title: localized("Guide"), url: Links.guide)
            Divider().overlay(Palette.line)
            SettingsLink(title: localized("Troubleshooting"), url: Links.troubleshooting)
            Divider().overlay(Palette.line)
            SettingsLink(title: localized("Report a problem"), url: Links.issues)
        }
    }
}

/// A mono uppercase label over a raised card of rows, like the launcher's device rows.
private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(BrandFonts.mono(11, .medium, relativeTo: .caption)).tracking(1.6).foregroundStyle(Palette.muted).padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content() }
                .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Palette.line))
        }
    }
}

private struct SettingsToggle: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(BrandFonts.sans(15, .semibold, relativeTo: .body))
                Text(detail).font(BrandFonts.sans(13, relativeTo: .footnote)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.switch)
        .tint(Palette.signal)
        // Named on the switch itself: the Mac's switch style leaves it unnamed otherwise.
        .accessibilityLabel(title)
        .accessibilityHint(detail)
        .padding(14)
    }
}

private struct SettingsLink: View {
    let title: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack {
                Text(title).font(BrandFonts.sans(15, relativeTo: .body))
                Spacer()
                Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.muted)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .foregroundStyle(Palette.bone)
    }
}

/// One shape in the picture section, drawn as its own outline so the choice reads at a glance.
private struct AspectChip: View {
    let preset: AspectPreset
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                outline.frame(width: 40, height: 28)
                Text(preset == .automatic ? localized("Auto") : preset.title).font(BrandFonts.mono(11, .medium, relativeTo: .caption))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, minHeight: 72)
            .foregroundStyle(isSelected ? Palette.signal : Palette.bone)
            .background(isSelected ? Palette.signal.opacity(0.1) : .white.opacity(0.03), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(isSelected ? Palette.signal.opacity(0.5) : Palette.line))
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(localized(english: preset.title))
        .accessibilityHint(localized(english: preset.detail))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var outline: some View {
        if let ratio = preset.ratio {
            RoundedRectangle(cornerRadius: 3).stroke(lineWidth: 1.5).aspectRatio(ratio, contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 3).stroke(style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).aspectRatio(16.0 / 9, contentMode: .fit)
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
