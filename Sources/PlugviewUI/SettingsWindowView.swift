#if os(macOS)
    import PlugviewCore
    import SwiftUI

    /// The Mac's settings (⌘,): a sidebar of panes, every change saved and applied at once.
    public struct SettingsWindowView: View {
        @Bindable private var options: PlayerOptions
        private let controls: ControlsModel
        private let menuBar: MenuBarModel
        private let license: LicenseModel?
        private let onClose: () -> Void

        /// `license` is `nil` until plugview Pro is on sale, which hides its pane.
        public init(options: PlayerOptions, controls: ControlsModel, menuBar: MenuBarModel, license: LicenseModel? = nil, onClose: @escaping () -> Void) {
            self.options = options
            self.controls = controls
            self.menuBar = menuBar
            self.license = license
            self.onClose = onClose
        }

        public var body: some View {
            HStack(spacing: 0) {
                sidebar
                Rectangle().fill(Palette.line).frame(width: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) { paneContent }
                        .padding(24)
                        .padding(.top, 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // A new pane starts at its top.
                .id(options.pane)
            }
            .ignoresSafeArea()
            // Escape closes the window; an invisible button is how SwiftUI takes the key whatever has focus.
            .background {
                Button(localized("Close"), action: onClose).keyboardShortcut(.cancelAction).opacity(0).accessibilityHidden(true)
            }
            .foregroundStyle(Palette.bone)
            .background(Palette.surface)
            .tint(Palette.signal)
            .environment(\.colorScheme, .dark)
        }

        private var sidebar: some View {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(SettingsPane.allCases.filter { $0 != .pro || license != nil }, id: \.self) { pane in
                    SidebarButton(pane: pane, isSelected: options.pane == pane) { options.pane = pane }
                }
                Spacer()
            }
            // Below the window's buttons, which float over the sidebar.
            .padding(.top, 44)
            .padding(.horizontal, 10)
            .frame(width: 176)
            .background(Palette.cathode)
        }

        @ViewBuilder private var paneContent: some View {
            switch options.pane {
            case .general: generalPane
            case .picture: picturePane
            case .sound: soundPane
            case .recording: recordingPane
            case .profiles: ProfilesPane(options: options, controls: controls)
            case .shortcuts: shortcutsPane
            case .card: cardPane
            case .pro: if let license { LicensePane(license: license) }
            case .about: SettingsSection(title: localized("ABOUT")) { AboutRows() }
            }
        }

        @ViewBuilder private var generalPane: some View {
            SettingsSection(title: localized("GENERAL")) {
                SettingsToggle(
                    title: localized("Open when a card is plugged in"),
                    detail: localized("Needs plugview in the menu bar: keep it running, or launch it at login."),
                    isOn: Binding(get: { menuBar.opensOnPlugIn }, set: { menuBar.setOpensOnPlugIn($0) }))
                line
                SettingsToggle(
                    title: localized("Stay in the menu bar when closed"),
                    detail: localized("Closing the window releases the card; plugview keeps watching for it here."),
                    isOn: Binding(get: { menuBar.keepsRunningInMenuBar }, set: { menuBar.setKeepsRunningInMenuBar($0) }))
                if menuBar.canLaunchAtLogin {
                    line
                    SettingsToggle(
                        title: localized("Launch at login"), detail: menuBar.launchAtLoginNote ?? localized("Waits in the menu bar until you need it."),
                        isOn: Binding(get: { menuBar.launchesAtLogin }, set: { menuBar.setLaunchesAtLogin($0) }))
                }
            }
            SettingsSection(title: localized("UPDATES")) {
                SettingsToggle(
                    title: localized("Check for updates daily"), detail: localized("Asks plugview.app for the latest version."),
                    isOn: Binding(get: { menuBar.checksForUpdates }, set: { menuBar.setChecksForUpdates($0) }))
                line
                UpdateRow(menuBar: menuBar).font(BrandFonts.sans(13)).padding(14)
            }
        }

        @ViewBuilder private var picturePane: some View {
            SettingsSection(title: localized("PICTURE")) {
                ShapeSettings(options: options)
                line
                SettingsToggle(
                    title: localized("Sharp pixels"),
                    detail: localized("Enlarges the picture only by whole numbers (2×, 3×…), so pixel art stays even. Black space fills the rest."),
                    isOn: $options.usesWholePixels)
            }
            SettingsSection(title: localized("LOOK")) {
                ProLabel(options: options)
                let shownLook = options.proAccess.isAllowed ? options.look : .none
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        ForEach(PictureLook.allCases, id: \.self) { look in
                            LookChip(look: look, isSelected: shownLook == look) { options.look = look }
                        }
                    }
                    Text(shownLook.detail).font(BrandFonts.mono(11)).foregroundStyle(Palette.muted)
                }
                .padding(14)
                .requiresPro(options)
                if shownLook != .none {
                    line
                    SettingsRow(title: localized("Strength")) {
                        ChoiceChips(choices: LookStrength.allCases, selection: $options.lookStrength) { $0.title }
                    }
                }
            }
            if !controls.modes.isEmpty {
                SettingsSection(title: localized("CARD")) {
                    SettingsRow(title: localized("Resolution")) { ModePickerButton(controls: controls).accessibilityLabel(localized("Resolution")) }
                    line
                    SettingsToggle(
                        title: localized("Full-range colors"), detail: localized("Turn on if blacks look gray and colors washed out"),
                        isOn: Binding(get: { controls.expandsLimitedRange }, set: { controls.setExpandsLimitedRange($0) }))
                }
            }
            note(
                options.pictureCardName == nil
                    ? localized("No card is connected: this shape is for every card without its own.") : localized("plugview remembers these for each card."))
        }

        @ViewBuilder private var soundPane: some View {
            SettingsSection(title: localized("SOUND")) {
                SettingsRow(title: localized("Volume"), detail: localized("Only plugview's volume, remembered between launches.")) {
                    HStack(spacing: 10) {
                        VolumeTrack(percent: controls.effectiveVolumePercent, onChange: controls.setVolume)
                        Text("\(controls.effectiveVolumePercent)%").font(BrandFonts.mono(12)).monospacedDigit().frame(width: 40, alignment: .trailing)
                    }
                }
                line
                SettingsToggle(
                    title: localized("Mute"), detail: localized("Until you turn it off or quit."),
                    isOn: Binding(get: { controls.isMuted }, set: { if $0 != controls.isMuted { controls.toggleMute() } }))
                line
                SettingsRow(
                    title: localized("Delay"),
                    detail: localized("Plays the sound later, for a TV or projector that shows the picture late. Off is the fastest.")
                ) {
                    HStack(spacing: 8) {
                        Text(options.audioDelayMs == 0 ? localized("Off") : localized("\(options.audioDelayMs) ms")).font(BrandFonts.mono(12))
                            .monospacedDigit().accessibilityHidden(true)
                        Stepper(localized("Delay"), value: $options.audioDelayMs, in: 0...AudioDelay.maxMs, step: AudioDelay.stepMs).labelsHidden()
                            .accessibilityValue(localized("\(options.audioDelayMs) ms"))
                    }
                }
                if options.isSoundBlocked {
                    line
                    SettingsRow(title: localized("No sound: microphone access is off"), detail: localized("macOS treats the card's sound as a microphone.")) {
                        Button(localized("Open System Settings"), action: options.openSoundPrivacySettings).buttonStyle(PanelButtonStyle(isPrimary: true))
                    }
                }
            }
        }

        @ViewBuilder private var recordingPane: some View {
            SettingsSection(title: localized("RECORDING")) { CaptureToggles(options: options) }
            SettingsSection(title: localized("OPTIONS")) {
                SettingsRow(title: localized("Replay length")) {
                    ChoiceChips(choices: ReplayLength.allCases, selection: $options.replayLength) { localized("\($0.rawValue) s") }
                }
                line
                SettingsRow(title: localized("Video quality"), detail: options.recordingQuality.detail) {
                    ChoiceChips(choices: RecordingQuality.allCases, selection: $options.recordingQuality) { $0.title }
                }
                line
                SettingsRow(title: localized("Save to"), detail: options.recordingFolder) {
                    HStack(spacing: 6) {
                        Button(localized("Show"), action: options.showRecordingFolder).accessibilityLabel(localized("Show the recordings folder"))
                        Button(localized("Choose…"), action: options.chooseRecordingFolder).accessibilityLabel(localized("Choose the recordings folder"))
                    }
                    .buttonStyle(PanelButtonStyle(isPrimary: false))
                }
            }
            note(localized("Changing recording, its quality or replay restarts the picture for a moment. During a recording, it waits until you stop."))
        }

        private var shortcutsPane: some View {
            SettingsSection(title: localized("SHORTCUTS")) {
                ForEach(Array(Self.shortcuts.enumerated()), id: \.offset) { index, shortcut in
                    if index > 0 { line }
                    HStack {
                        Text(shortcut.title).font(BrandFonts.sans(14))
                        Spacer()
                        Text(shortcut.keys).font(BrandFonts.mono(12, .medium)).foregroundStyle(Palette.signal)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                }
            }
        }

        /// The keys `spec/README.md` lists for the Mac ("Keys in the window").
        private static let shortcuts: [(title: String, keys: String)] = [
            (localized("Full Screen"), "F"), (localized("Mute"), "M"), (localized("Volume"), "↑ ↓"), (localized("Screenshot"), "S"),
            (localized("Record"), "⌘R"), (localized("Instant replay"), "⌘B"), (localized("Resolution"), "R"), (localized("Actual Size"), "⌘0"),
            (localized("Zoom In"), "⌘+"), (localized("Zoom Out"), "⌘-"), (localized("Mini player"), "⇧⌘M"), (localized("Keep on Top"), "⌥⌘T"),
            (localized("Clips"), "⌘L"), (localized("Settings"), "⌘,"),
        ]

        @ViewBuilder private var cardPane: some View {
            SettingsSection(title: localized("CARD")) {
                if controls.devices.count > 1 {
                    SettingsRow(title: localized("Device")) {
                        PanelMenu(title: controls.devices.first { $0.uniqueID == controls.playingDeviceID }?.name ?? controls.devices[0].name) {
                            DeviceMenuItems(model: controls)
                        }
                        .accessibilityLabel(localized("Device"))
                    }
                    line
                }
                if options.cardDetails.isEmpty {
                    Text(localized("No card is playing.")).font(BrandFonts.sans(14)).foregroundStyle(Palette.muted).padding(14)
                } else {
                    CardFacts(details: options.cardDetails)
                }
            }
            SettingsSection(title: localized("HELP")) { SignalHelpToggle(options: options) }
        }

        private var line: some View { Divider().overlay(Palette.line) }

        private func note(_ text: String) -> some View {
            Text(text).font(BrandFonts.sans(12)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }
    }

    /// Saved console setups: use one, save the current one, delete.
    private struct ProfilesPane: View {
        let options: PlayerOptions
        let controls: ControlsModel
        @State private var name = ""

        var body: some View {
            SettingsSection(title: localized("PROFILES")) {
                ProLabel(options: options)
                if controls.profiles.isEmpty {
                    Text(localized("A profile keeps the shape, look, colors and sound delay for one console. Set them up, then save them here."))
                        .font(BrandFonts.sans(13)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true).padding(14)
                }
                ForEach(controls.profiles) { profile in
                    row(profile)
                    Divider().overlay(Palette.line)
                }
                HStack(spacing: 8) {
                    TextField(localized("Console name"), text: $name).textFieldStyle(.plain).font(BrandFonts.sans(14)).onSubmit(save)
                        .padding(.horizontal, 10).frame(minHeight: 28)
                        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                    Button(localized("Save current setup"), action: save).buttonStyle(PanelButtonStyle(isPrimary: true))
                        .disabled(ConsoleProfile.normalizedName(name) == nil)
                }
                .padding(14)
                .requiresPro(options)
            }
            Text(localized("Saving under a name you already have replaces it. Switch profiles from the controls or the menu bar."))
                .font(BrandFonts.sans(12)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
        }

        private func row(_ profile: ConsoleProfile) -> some View {
            SettingsRow(title: profile.name, detail: profile.setup.summary) {
                HStack(spacing: 6) {
                    if profile.id == controls.activeProfileID {
                        Label(localized("In use"), systemImage: "checkmark").font(BrandFonts.mono(12)).foregroundStyle(Palette.signal)
                    } else {
                        Button(localized("Use")) { controls.applyProfile(profile) }.accessibilityLabel(localized("Use \(profile.name)"))
                            .requiresPro(options)
                    }
                    Button {
                        options.deleteProfile(profile)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help(localized("Delete"))
                    .accessibilityLabel(localized("Delete \(profile.name)"))
                }
                .buttonStyle(PanelButtonStyle(isPrimary: false))
            }
        }

        private func save() {
            guard let name = ConsoleProfile.normalizedName(name) else { return }
            options.saveProfile(name)
            self.name = ""
        }
    }

    /// One look, previewed on a small test picture with the real overlay.
    private struct LookChip: View {
        let look: PictureLook
        let isSelected: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                VStack(spacing: 8) {
                    LookPreview(look: look).frame(height: 44).clipShape(RoundedRectangle(cornerRadius: 4)).accessibilityHidden(true)
                    Text(look.title).font(BrandFonts.mono(11, .medium)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .padding(8)
                .frame(maxWidth: .infinity)
                .foregroundStyle(isSelected ? Palette.signal : Palette.bone)
                .background(isSelected ? Palette.signal.opacity(0.1) : .white.opacity(0.03), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(isSelected ? Palette.signal.opacity(0.5) : Palette.line))
                .contentShape(RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(look.title)
            .accessibilityHint(look.detail)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }

    private struct SidebarButton: View {
        let pane: SettingsPane
        let isSelected: Bool
        let action: () -> Void
        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                HStack(spacing: 9) {
                    Image(systemName: pane.symbol).font(.system(size: 13)).frame(width: 18).accessibilityHidden(true)
                    Text(pane.title).font(BrandFonts.sans(13, isSelected ? .semibold : .regular))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(isSelected ? Palette.signal : Palette.bone)
                .padding(.horizontal, 10)
                .frame(minHeight: 32)
                .background(isSelected ? Palette.signal.opacity(0.12) : .white.opacity(isHovered ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }

    /// A few short choices side by side, the picked one in amber.
    struct ChoiceChips<Choice: Hashable>: View {
        let choices: [Choice]
        @Binding var selection: Choice
        let title: (Choice) -> String

        var body: some View {
            HStack(spacing: 6) {
                ForEach(choices, id: \.self) { choice in
                    let isSelected = selection == choice
                    Button {
                        selection = choice
                    } label: {
                        Text(title(choice)).font(BrandFonts.mono(12, .medium)).fixedSize()
                            .padding(.horizontal, 10)
                            .frame(minHeight: 28)
                            .foregroundStyle(isSelected ? Palette.signal : Palette.bone)
                            .background(isSelected ? Palette.signal.opacity(0.1) : .white.opacity(0.03), in: RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(isSelected ? Palette.signal.opacity(0.5) : Palette.line))
                            .contentShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    extension SettingsPane {
        var title: String {
            switch self {
            case .general: localized("General")
            case .picture: localized("Picture")
            case .sound: localized("Sound")
            case .recording: localized("Recording")
            case .profiles: localized("Profiles")
            case .shortcuts: localized("Shortcuts")
            case .card: localized("Card")
            case .pro: "Pro"
            case .about: localized("About")
            }
        }

        var symbol: String {
            switch self {
            case .general: "gearshape"
            case .picture: "aspectratio"
            case .sound: "speaker.wave.2"
            case .recording: "record.circle"
            case .profiles: "gamecontroller"
            case .shortcuts: "keyboard"
            case .card: "cable.connector.horizontal"
            case .pro: "key"
            case .about: "info.circle"
            }
        }
    }

    extension PictureLook {
        var title: String {
            switch self {
            case .none: localized("None")
            case .scanlines: localized("Scanlines")
            case .crt: localized("Picture tube")
            case .handheld: localized("Handheld")
            }
        }

        var detail: String {
            switch self {
            case .none: localized("The picture exactly as the card sends it")
            case .scanlines: localized("Dark lines between the rows, like an old TV")
            case .crt: localized("Scanlines, fine stripes and darker corners")
            case .handheld: localized("The pixel grid of a handheld screen")
            }
        }
    }

    extension LookStrength {
        var title: String {
            switch self {
            case .light: localized("Light")
            case .medium: localized("Medium")
            case .strong: localized("Strong")
            }
        }
    }

    extension PictureSetup {
        /// What differs from a plain picture, e.g. "4:3 · Scanlines · 120 ms".
        var summary: String {
            var parts = [aspect == .automatic ? localized("Automatic") : aspect.title]
            if usesWholePixels { parts.append(localized("Sharp pixels")) }
            if look != .none { parts.append(look.title) }
            if expandsLimitedRange { parts.append(localized("Full-range colors")) }
            if audioDelayMs > 0 { parts.append(localized("\(audioDelayMs) ms")) }
            return parts.joined(separator: " · ")
        }
    }

    extension RecordingQuality {
        var title: String {
            switch self {
            case .automatic: localized("Auto")
            case .high: localized("High")
            case .small: localized("Small")
            }
        }

        var detail: String {
            switch self {
            case .automatic: localized("macOS chooses.")
            case .high: localized("About 180 MB a minute at 1080p60.")
            case .small: localized("About 60 MB a minute at 1080p60.")
            }
        }
    }
#endif
