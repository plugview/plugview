import PlugviewCore
import SwiftUI

/// A mono uppercase label over a raised card of rows, like the launcher's device rows.
struct SettingsSection<Content: View>: View {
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

struct SettingsToggle: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(BrandFonts.sans(15, .semibold, relativeTo: .body))
                Text(detail).font(BrandFonts.sans(13, relativeTo: .footnote)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
            // The Mac's switch hugs its label; this lines every switch up on the right.
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .tint(Palette.signal)
        // Named on the switch itself: the Mac's switch style leaves it unnamed otherwise.
        .accessibilityLabel(title)
        .accessibilityHint(detail)
        .padding(14)
    }
}

struct SettingsLink: View {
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

/// The picture's shape for the current card, and whether the console's own side bars are cut off.
struct ShapeSettings: View {
    @Bindable var options: PlayerOptions

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(localized("Shape")).font(BrandFonts.sans(15, .semibold, relativeTo: .body))
                Spacer()
                if let name = options.pictureCardName {
                    Text(name).font(BrandFonts.mono(11, relativeTo: .caption)).foregroundStyle(Palette.muted)
                }
            }
            HStack(spacing: 8) {
                ForEach(AspectPreset.allCases, id: \.self) { preset in
                    AspectChip(preset: preset, isSelected: options.aspect == preset) { options.aspect = preset }
                }
            }
            Text(localized(english: options.aspect.detail)).font(BrandFonts.mono(11, relativeTo: .caption)).foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        if options.aspect != .automatic {
            Divider().overlay(Palette.line)
            SettingsToggle(
                title: localized("Cut off black side bars"),
                detail: localized("For a console that already sends black bars around its picture. Off, the whole picture is squeezed into the shape."),
                isOn: $options.cropsToShape)
        }
    }
}

/// Marks a card of plugview Pro features: a preview, the way to get Pro while locked, nothing once unlocked.
struct ProLabel: View {
    let options: PlayerOptions

    var body: some View {
        switch options.proAccess {
        case .preview: text(localized("Pro preview: free for now")).padding(.horizontal, 14).padding(.top, 14)
        case .locked:
            HStack {
                text(localized("Part of plugview Pro"))
                Spacer()
                Button(localized("See Pro")) { options.pane = .pro }.buttonStyle(PanelButtonStyle(isPrimary: true))
            }
            .padding(.horizontal, 14).padding(.top, 14)
        case .unlocked: EmptyView()
        }
    }

    private func text(_ text: String) -> some View {
        Text(text).font(BrandFonts.mono(11, .medium, relativeTo: .caption)).foregroundStyle(Palette.signal)
    }
}

extension View {
    /// Dims and disables Pro controls while they are locked.
    func requiresPro(_ options: PlayerOptions) -> some View {
        disabled(!options.proAccess.isAllowed).opacity(options.proAccess.isAllowed ? 1 : 0.45)
    }
}

extension PlayerOptions {
    /// What a saved Pro switch shows: off while locked, because it does nothing then.
    fileprivate func proSwitch(_ path: ReferenceWritableKeyPath<PlayerOptions, Bool>) -> Binding<Bool> {
        Binding(get: { self.proAccess.isAllowed && self[keyPath: path] }, set: { self[keyPath: path] = $0 })
    }
}

/// Recording and instant replay on or off, labelled as the Pro features they are.
struct CaptureToggles: View {
    let options: PlayerOptions

    var body: some View {
        ProLabel(options: options)
        SettingsToggle(
            title: localized("Record button"),
            detail: localized(
                "Adds a record button to the controls. Videos go to \(options.saveDestination) with the card's sound. Off keeps the picture path as light as possible."
            ),
            isOn: options.proSwitch(\.allowsRecording)
        )
        .requiresPro(options)
        Divider().overlay(Palette.line)
        SettingsToggle(
            title: localized("Instant replay"),
            detail: localized(
                "Keeps the last \(options.replayLength.rawValue) seconds so you can watch or save a moment after it happens. Encodes every frame while on, which uses more battery."
            ),
            isOn: options.proSwitch(\.keepsReplay)
        )
        .requiresPro(options)
    }
}

struct SignalHelpToggle: View {
    @Bindable var options: PlayerOptions

    var body: some View {
        SettingsToggle(
            title: localized("Signal help"),
            detail: localized("Reconnects when the picture stops, and says what to check when the picture or sound is missing."),
            isOn: $options.watchesSignal)
    }
}

struct CardFacts: View {
    let details: [CardDetail]

    var body: some View {
        ForEach(Array(details.enumerated()), id: \.element.id) { index, detail in
            if index > 0 { Divider().overlay(Palette.line) }
            SettingsRow(title: detail.label) {
                Text(detail.value).font(BrandFonts.mono(12, .medium, relativeTo: .footnote)).foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.trailing)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct AboutRows: View {
    var body: some View {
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

/// A title with a control or a value on the right.
struct SettingsRow<Control: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let control: () -> Control

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(BrandFonts.sans(15, .semibold, relativeTo: .body))
                if let detail {
                    Text(detail).font(BrandFonts.sans(13, relativeTo: .footnote)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control()
        }
        .padding(14)
    }
}
