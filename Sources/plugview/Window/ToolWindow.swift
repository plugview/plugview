import AppKit
import SwiftUI

/// Settings and clips: a dark window with no visible title bar, which says when it closes.
final class ToolWindow: NSWindow, NSWindowDelegate {
    var onClose: () -> Void = {}

    func setContent(_ view: some View, size: NSSize) {
        let controller = NSHostingController(rootView: view)
        // Scrolling content has almost no ideal height, so letting it size the window shrank it to a strip.
        controller.sizingOptions = []
        contentViewController = controller
        setContentSize(size)
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}

/// `level` follows the player's, so the window is never hidden behind one that is kept on top.
@MainActor
func makeToolWindow(title: String, size: NSSize, minSize: NSSize, level: NSWindow.Level = .normal) -> ToolWindow {
    let window = ToolWindow(
        contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered,
        defer: false)
    window.delegate = window
    window.titlebarAppearsTransparent = true
    window.appearance = NSAppearance(named: .darkAqua)
    // Names the window for VoiceOver and the Window menu.
    window.title = title
    window.titleVisibility = .hidden
    window.isReleasedWhenClosed = false
    window.level = level
    // Over a player in full screen, too.
    window.collectionBehavior.insert(.fullScreenAuxiliary)
    window.contentMinSize = minSize
    return window
}
