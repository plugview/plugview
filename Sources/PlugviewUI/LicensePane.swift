#if os(macOS)
    import PlugviewCore
    import SwiftUI

    /// Activate, renew or remove plugview Pro on this Mac.
    struct LicensePane: View {
        let license: LicenseModel
        @State private var key = ""
        @State private var isConfirmingDeactivation = false

        var body: some View {
            SettingsSection(title: "PRO") {
                statusRow
                if let message = license.errorMessage {
                    Divider().overlay(Palette.line)
                    Text(message).font(BrandFonts.sans(13)).foregroundStyle(Palette.tally).fixedSize(horizontal: false, vertical: true).padding(14)
                }
                if license.status == .none {
                    Divider().overlay(Palette.line)
                    keyField
                }
            }
            if license.status == .none { benefits }
            Text(localized("Your key works on 3 computers. plugview checks it about once a month, and you can be offline for 14 days more."))
                .font(BrandFonts.sans(12)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }

        @ViewBuilder private var statusRow: some View {
            switch license.status {
            case .none:
                SettingsRow(title: localized("Free"), detail: localized("You can always play for free. Pro adds the extras below.")) {
                    HStack(spacing: 8) {
                        progress
                        Link(localized("Get Pro"), destination: Links.pro).buttonStyle(PanelButtonStyle(isPrimary: true))
                    }
                }
            case .active(let date):
                SettingsRow(
                    title: localized("Pro is active"),
                    detail: localized("Thank you for supporting plugview. You can be offline until \(date.formatted(date: .long, time: .omitted)).")
                ) {
                    HStack(spacing: 8) {
                        progress
                        deactivateButton
                    }
                }
            case .expired:
                SettingsRow(title: localized("Pro is paused"), detail: localized("Go online once and it comes back.")) {
                    HStack(spacing: 8) {
                        progress
                        Button(localized("Try again"), action: license.refresh).buttonStyle(PanelButtonStyle(isPrimary: true)).disabled(license.isWorking)
                        deactivateButton
                    }
                }
            }
        }

        private var benefits: some View {
            SettingsSection(title: localized("WHAT PRO ADDS")) {
                ForEach(Array(Self.benefits.enumerated()), id: \.offset) { index, benefit in
                    if index > 0 { Divider().overlay(Palette.line) }
                    HStack(spacing: 12) {
                        Image(systemName: benefit.symbol).font(.system(size: 15)).frame(width: 22).foregroundStyle(Palette.signal).accessibilityHidden(true)
                        Text(benefit.text).font(BrandFonts.sans(14)).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.vertical, 11)
                }
            }
        }

        private static let benefits: [(symbol: String, text: String)] = [
            ("gobackward", localized("Instant replay: watch or save the last seconds")),
            ("record.circle", localized("Recording, with the console's sound")),
            ("tv", localized("Retro looks: scanlines, picture tube, handheld")),
            ("gamecontroller", localized("A profile for each console")),
        ]

        private var deactivateButton: some View {
            Button(localized("Deactivate")) { isConfirmingDeactivation = true }
                .buttonStyle(PanelButtonStyle(isPrimary: false))
                .disabled(license.isWorking)
                .confirmationDialog(localized("Deactivate Pro on this Mac?"), isPresented: $isConfirmingDeactivation) {
                    Button(localized("Deactivate"), role: .destructive, action: license.deactivate)
                } message: {
                    Text(localized("This frees one of your 3 computers. You need your key to activate it again."))
                }
        }

        @ViewBuilder private var progress: some View {
            if license.isWorking { ProgressView().controlSize(.small) }
        }

        private var keyField: some View {
            HStack(spacing: 8) {
                TextField("PLUG-XXXX-XXXX-XXXX-XXXX-XXXX", text: $key).textFieldStyle(.plain).font(BrandFonts.mono(13)).autocorrectionDisabled()
                    .onSubmit(activate)
                    .padding(.horizontal, 10).frame(minHeight: 28)
                    .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                    .accessibilityLabel(localized("License key"))
                Button(localized("Activate"), action: activate).buttonStyle(PanelButtonStyle(isPrimary: !trimmedKey.isEmpty))
                    .disabled(trimmedKey.isEmpty || license.isWorking)
                Link(localized("Lost your key?"), destination: Links.findKey).buttonStyle(PanelButtonStyle(isPrimary: false))
            }
            .padding(14)
        }

        private var trimmedKey: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }

        private func activate() {
            guard !trimmedKey.isEmpty, !license.isWorking else { return }
            license.activate(trimmedKey)
        }
    }
#endif
