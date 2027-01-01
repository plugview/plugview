import AppKit
import PlugviewUI

/// The app's menu bar: About, Settings, updates and Edit (app launch only), Hide, Quit, Toggle Full Screen, the video's key
/// shortcuts, recording and replay (app launch only), Minimize, Zoom.
@MainActor
func makeMainMenu(hasMenuBarItem: Bool) -> NSMenu {
    let appMenu = NSMenu()
    appMenu.addItem(withTitle: localized("About plugview"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
    if hasMenuBarItem {
        // AppDelegate handles both, in the settings window.
        appMenu.addItem(withTitle: localized("Check for Updates…"), action: #selector(AppDelegate.checkForUpdates(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: localized("Settings…"), action: #selector(AppDelegate.showSettings(_:)), keyEquivalent: ",")
    }
    appMenu.addItem(.separator())
    appMenu.addItem(withTitle: localized("Hide plugview"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    appMenu.addItem(withTitle: localized("Quit plugview"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    // Without these items ⌘V and the rest do nothing in the license key and profile name fields.
    let editMenu = NSMenu(title: localized("Edit"))
    editMenu.addItem(withTitle: localized("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
    editMenu.addItem(withTitle: localized("Redo"), action: Selector(("redo:")), keyEquivalent: "Z")
    editMenu.addItem(.separator())
    editMenu.addItem(withTitle: localized("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    editMenu.addItem(withTitle: localized("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    editMenu.addItem(withTitle: localized("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    editMenu.addItem(withTitle: localized("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

    let viewMenu = NSMenu(title: localized("View"))
    let fullScreenItem = viewMenu.addItem(withTitle: localized("Toggle Full Screen"), action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
    fullScreenItem.keyEquivalentModifierMask = [.control, .command]
    viewMenu.addItem(.separator())
    // PlayerWindowController handles these through the responder chain.
    viewMenu.addItem(withTitle: localized("Actual Size"), action: #selector(PlayerWindowController.showActualSize(_:)), keyEquivalent: "0")
    viewMenu.addItem(withTitle: localized("Zoom In"), action: #selector(PlayerWindowController.zoomVideoIn(_:)), keyEquivalent: "+")
    viewMenu.addItem(withTitle: localized("Zoom Out"), action: #selector(PlayerWindowController.zoomVideoOut(_:)), keyEquivalent: "-")
    viewMenu.addItem(.separator())
    let keepOnTopItem = viewMenu.addItem(withTitle: localized("Keep on Top"), action: #selector(PlayerWindowController.toggleKeepOnTop(_:)), keyEquivalent: "t")
    keepOnTopItem.keyEquivalentModifierMask = [.option, .command]

    if hasMenuBarItem {
        let miniPlayerItem = viewMenu.addItem(
            withTitle: localized("Mini player"), action: #selector(PlayerWindowController.toggleMiniPlayer(_:)), keyEquivalent: "m")
        miniPlayerItem.keyEquivalentModifierMask = [.shift, .command]
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: localized("Clips"), action: #selector(AppDelegate.showClips(_:)), keyEquivalent: "l")
    }

    // The video's plain-key shortcuts, listed so they can be found; PlayerWindowController handles them.
    // U+F700 and U+F701 are NSUpArrowFunctionKey and NSDownArrowFunctionKey.
    let controlsMenu = NSMenu(title: localized("Controls"))
    for (title, action, key) in [
        (localized("Mute"), #selector(PlayerWindowController.toggleMute(_:)), "m"),
        (localized("Volume Up"), #selector(PlayerWindowController.volumeUp(_:)), "\u{F700}"),
        (localized("Volume Down"), #selector(PlayerWindowController.volumeDown(_:)), "\u{F701}"),
        (localized("Screenshot"), #selector(PlayerWindowController.takeScreenshot(_:)), "s"),
        (localized("Resolution…"), #selector(PlayerWindowController.showModePicker(_:)), "r"),
    ] {
        controlsMenu.addItem(withTitle: title, action: action, keyEquivalent: key).keyEquivalentModifierMask = []
    }
    if hasMenuBarItem {
        // AppDelegate handles both; while one is off in Settings, its item opens Settings there.
        controlsMenu.addItem(.separator())
        controlsMenu.addItem(withTitle: localized("Record"), action: #selector(AppDelegate.toggleRecordingFromMenu(_:)), keyEquivalent: "r")
        controlsMenu.addItem(withTitle: localized("Instant replay"), action: #selector(AppDelegate.showReplayFromMenu(_:)), keyEquivalent: "b")
    }

    let windowMenu = NSMenu(title: localized("Window"))
    windowMenu.addItem(withTitle: localized("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
    windowMenu.addItem(withTitle: localized("Zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
    windowMenu.addItem(.separator())
    windowMenu.addItem(withTitle: localized("Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    NSApp.windowsMenu = windowMenu

    let mainMenu = NSMenu()
    for submenu in [appMenu] + (hasMenuBarItem ? [editMenu] : []) + [viewMenu, controlsMenu, windowMenu] {
        mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = submenu
    }
    return mainMenu
}
