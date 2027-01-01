import Foundation
import PlugviewCore
import SwiftUI
import Testing

@testable import PlugviewUI

/// Renders every launcher state to PNG for visual review against the roadmap mockups.
///
/// English goes to the output folder and Spanish to its `es/` subfolder.
///
/// Runs only when `PLUGVIEW_RENDER_DIR` names an output folder, e.g.
/// `PLUGVIEW_RENDER_DIR=/tmp/launcher swift test --filter LauncherSnapshots`.
@MainActor
@Suite struct LauncherSnapshots {
    nonisolated static let outputDirectory = ProcessInfo.processInfo.environment["PLUGVIEW_RENDER_DIR"].map { URL(filePath: $0) }

    @Test(.enabled(if: outputDirectory != nil)) func renderEveryState() throws {
        let outputDirectory = try #require(Self.outputDirectory)
        BrandFonts.register()
        try renderAll(to: outputDirectory)

        let spanish = try #require(ResourceBundle.found?.path(forResource: "es", ofType: "lproj").flatMap(Bundle.init(path:)))
        ResourceBundle.strings = spanish
        defer { ResourceBundle.strings = ResourceBundle.found }
        let spanishDirectory = outputDirectory.appending(path: "es")
        try FileManager.default.createDirectory(at: spanishDirectory, withIntermediateDirectories: true)
        try renderAll(to: spanishDirectory)
    }

    private func renderAll(to outputDirectory: URL) throws {
        let card = DeviceInfo(uniqueID: "card", name: "UGREEN 25773", modelID: "", transport: .usb)
        let states: [(String, LauncherState, (LauncherModel) -> Void)] = [
            ("1-onboarding", .permissionNeeded(.camera), { $0.continueToPermissions = {} }),
            ("2-permission-prompt", .permissionNeeded(.camera), { _ in }),
            ("3-camera-denied", .permissionDenied(.camera), { _ in }),
            ("4-waiting", .waitingForSignal, { _ in }),
            (
                "5-ready", .ready([card]),
                {
                    $0.readyDetails = ["card": "1920×1080 · 60 fps · audio on"]
                    $0.play = { _ in }
                }
            ),
            (
                "5b-pick", .ready([card, DeviceInfo(uniqueID: "camlink", name: "Cam Link 4K", modelID: "", transport: .usb)]),
                {
                    $0.readyDetails = ["card": "1920×1080 · 60 fps · audio on", "camlink": "3840×2160 · 30 fps · no audio"]
                    $0.play = { _ in }
                }
            ),
            ("6-failed", .failed(CaptureFailure(deviceName: "UGREEN 25773", reason: "cannot be added (is another app using it?)")), { _ in }),
        ]
        for (name, state, configure) in states {
            let model = LauncherModel()
            model.state = state
            configure(model)
            try render(LauncherView(model: model).frame(width: 1280, height: 720), to: outputDirectory.appending(path: "\(name).png"))
        }

        let controls = ControlsModel()
        controls.volumePercent = 36
        controls.devices = [card, card]
        controls.modes = [ModeChoice(width: 1920, height: 1080, frameRate: 60), ModeChoice(width: 1280, height: 720, frameRate: 60)]
        controls.activeMode = controls.modes.first
        try render(ControlsView(model: controls).padding(20).background(Color.gray), to: outputDirectory.appending(path: "7-controls.png"))

        controls.canRecord = true
        controls.canReplay = true
        controls.openSettings = {}
        controls.recordingStartedAt = .now.addingTimeInterval(-83)
        try render(ControlsView(model: controls).padding(20).background(Color.gray), to: outputDirectory.appending(path: "7b-controls-recording.png"))
        try render(
            RecordingBadge(startedAt: .now.addingTimeInterval(-83)).padding(20).background(Color.gray), to: outputDirectory.appending(path: "7c-rec-badge.png"))
        controls.canRecord = false
        controls.canReplay = false
        controls.openSettings = nil
        controls.recordingStartedAt = nil

        let options = PlayerOptions()
        options.aspect = .standard4x3
        options.allowsRecording = true
        options.pictureCardName = "UGREEN 25773"
        options.recordingFolder = "~/Movies/plugview"
        options.saveDestination = localized("Movies")
        options.cardDetails = [CardDetail(label: localized("Card"), value: "UGREEN 25773"), CardDetail(label: localized("Mode"), value: "1920×1080 @ 60 fps")]
        let cardModes = [(2560, 1440, 30), (1920, 1080, 60), (1600, 1200, 60), (1280, 1024, 60), (1280, 720, 60), (720, 480, 60)]
        controls.modes = cardModes.map { ModeChoice(width: $0.0, height: $0.1, frameRate: $0.2) }
        controls.modeChoice = controls.modes[4]
        try render(ModePicker(model: controls) {}, to: outputDirectory.appending(path: "9-mode-picker.png"))

        let launcher = LauncherModel()
        launcher.state = .playing(card)
        let menuBar = MenuBarModel(version: plugviewVersion)
        menuBar.playingDetails = "1920×1080 @ 60 fps · \(localized("audio from \("UGREEN 25773")"))"
        menuBar.canLaunchAtLogin = true
        menuBar.updateStatus = .available(version: "0.3.1", url: URL(filePath: "/"), canInstall: true)
        try render(MenuBarView(launcher: launcher, controls: controls, menuBar: menuBar), to: outputDirectory.appending(path: "8-menu-bar.png"))

        let retro = PictureSetup(aspect: .standard4x3, look: .crt)
        controls.profiles = [ConsoleProfile(name: "SNES", setup: retro), ConsoleProfile(name: "Switch", setup: PictureSetup())]
        controls.activeProfileID = controls.profiles[0].id
        controls.toggleMiniPlayer = {}
        try render(ControlsView(model: controls).padding(24).background(.gray), to: outputDirectory.appending(path: "7d-controls-profiles.png"))
        controls.isMiniPlayer = true
        try render(ControlsView(model: controls).padding(24).background(.gray), to: outputDirectory.appending(path: "7e-controls-mini.png"))
        controls.isMiniPlayer = false
        options.look = .crt
        let license = LicenseModel()

        let clips = ClipsModel()
        clips.clips = [ClipKind.recording, .replay, .trim, .screenshot].enumerated().map { index, kind in
            Clip(
                url: URL(filePath: "/tmp/\(kind.rawValue)"), kind: kind, createdAt: Date(timeIntervalSince1970: 1_796_000_000 - Double(index) * 90_000),
                byteCount: 48_000_000 / (index + 1), seconds: kind == .screenshot ? nil : 92.0 / Double(index + 1))
        }
        clips.hasLoaded = true
        try renderHosted(ClipsView(model: clips) {}, size: NSSize(width: 940, height: 560), to: outputDirectory.appending(path: "14-clips.png"))
        clips.clips = []
        try renderHosted(ClipsView(model: clips) {}, size: NSSize(width: 940, height: 560), to: outputDirectory.appending(path: "14b-clips-empty.png"))

        // ImageRenderer draws no scroll views, so the settings window goes through an AppKit hosting view.
        for (index, pane) in SettingsPane.allCases.enumerated() {
            options.pane = pane
            try renderHosted(
                SettingsWindowView(options: options, controls: controls, menuBar: menuBar, license: license) {}, size: NSSize(width: 780, height: 640),
                to: outputDirectory.appending(path: "13-settings-\(index)-\(pane).png"))
        }

        // The same panes on a Mac without Pro, once it is on sale.
        options.proAccess = .locked
        for pane in [SettingsPane.picture, .recording, .profiles] {
            options.pane = pane
            try renderHosted(
                SettingsWindowView(options: options, controls: controls, menuBar: menuBar, license: license) {}, size: NSSize(width: 780, height: 640),
                to: outputDirectory.appending(path: "15-locked-\(pane).png"))
        }
        options.proAccess = .preview

        let notices: [(String, SignalNotice)] = [
            ("10-no-signal", .noSignal(deviceName: "UGREEN 25773", showsHelp: false)),
            ("10b-no-signal-help", .noSignal(deviceName: "UGREEN 25773", showsHelp: true)),
            ("11-black-picture", .blackPicture),
            ("12-no-game-sound", .noGameSound),
        ]
        for (name, notice) in notices {
            controls.signalNotice = notice
            try render(
                SignalNoticeView(model: controls).frame(width: 1280, height: 720).background(Color(white: 0.35)),
                to: outputDirectory.appending(path: "\(name).png"))
        }
    }

    private func renderHosted(_ view: some View, size: NSSize, to url: URL) throws {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        let hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: .now.addingTimeInterval(0.5))
        let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        try #require(bitmap.representation(using: .png, properties: [:])).write(to: url)
    }

    private func render(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.nsImage?.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
        try #require(image.representation(using: .png, properties: [:])).write(to: url)
    }
}
