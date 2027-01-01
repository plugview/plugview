import AppKit
import PlugviewCapture
import PlugviewCore
import PlugviewUI
import SwiftUI

/// The clips window (⌘L), app launches only.
extension AppDelegate {
    func setUpClips() {
        clips.loadThumbnail = { await ClipLibrary.thumbnail(for: $0) }
        clips.showInFinder = { NSWorkspace.shared.activateFileViewerSelecting([$0.url]) }
        clips.openFolder = { [weak self] in self?.playerOptions.showRecordingFolder() }
        clips.trim = { [weak self] clip, range in self?.trim(clip, to: range) }
        clips.moveToTrash = { [weak self] clip in self?.moveToTrash(clip) }
        menuBar.openClips = { [weak self] in
            self?.menuBarController?.closePanel()
            self?.openClips()
        }
    }

    @objc func showClips(_ sender: Any?) {
        openClips()
    }

    /// Opens the window, showing the clip at `url` large when given (a toast's Show).
    func openClips(showing url: URL? = nil) {
        NSApp.activate()
        if let clipsWindow {
            clipsWindow.makeKeyAndOrderFront(nil)
        } else {
            let size = NSSize(width: 940, height: 640)
            let window = makeToolWindow(
                title: localized("Clips"), size: size, minSize: NSSize(width: 640, height: 420),
                level: windowController.window?.level ?? .normal)
            window.setContent(ClipsView(model: clips) { [weak window] in window?.close() }, size: size)
            window.onClose = { [weak self] in
                self?.clipsWindow = nil
                self?.clips.opened = nil
            }
            clipsWindow = window
            window.center()
            window.makeKeyAndOrderFront(nil)
        }
        reloadClips(showing: url)
    }

    /// Reads the folders again; does nothing while the window is closed.
    func reloadClips(showing url: URL? = nil) {
        guard clipsWindow != nil else { return }
        Task {
            let folders = [settings.recordingDirectory ?? CaptureSession.moviesDirectory, CaptureSession.screenshotDirectory]
            let found = await ClipLibrary.clips(in: folders, excluding: capture.openRecording)
            clips.clips = found
            clips.hasLoaded = true
            if let url, let clip = found.first(where: { $0.url.standardizedFileURL == url.standardizedFileURL }) { clips.opened = clip }
        }
    }

    private func trim(_ clip: Clip, to range: ClosedRange<Double>) {
        guard !clips.isTrimming else { return }
        clips.isTrimming = true
        Task {
            defer { clips.isTrimming = false }
            do {
                reloadClips(showing: try await ClipLibrary.trim(clip.url, to: range))
            } catch {
                printError("\(error)")
                clips.errorMessage = localized("Could not save the trimmed clip")
            }
        }
    }

    private func moveToTrash(_ clip: Clip) {
        do {
            try FileManager.default.trashItem(at: clip.url, resultingItemURL: nil)
            clips.clips.removeAll { $0.url == clip.url }
        } catch {
            printError("could not move \(clip.url.path) to the Trash: \(error)")
            clips.errorMessage = localized("Could not move the clip to the Trash")
        }
    }
}
