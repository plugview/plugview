# Changelog

All notable changes to plugview are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- On Mac, choose a USB audio input next to the volume slider. The app remembers it for each capture card.

- The app can now ask for plugview Pro before recording, instant replay, looks and console profiles. It does not yet: until
  Pro is on sale they stay a free preview. When it does, nothing you saved is lost, clips stay yours to open and share, and
  playing, shapes, sharp pixels, color fixes and screenshots stay free.

### Changed

- Plainer words in Settings and in messages, in English and Spanish.

### Fixed

- Copy, paste, cut, undo and select all now work in the app's text boxes; the Mac app had no Edit menu.
- With the screen locked or asleep, or the window hidden, the Mac app took the missing frames for a lost signal and reopened the
  card every few seconds, which also cut a recording into pieces. It now waits until the picture can be seen again.

## [0.5.0] - 2026-12-31

The Mac app gets much faster, records, replays, and has a real settings window. Recording, instant replay, looks and console
profiles are a preview of plugview Pro, free for now.

### Changed

- **Much less delay on the Mac.** The picture reaches the screen about 95 ms sooner and the sound comes out about 90 ms sooner
  (measured on a UGREEN 25773; see `docs/PERFORMANCE.md`). macOS was holding the picture back to wait for its own slow sound
  output; plugview now plays the sound itself, apart from the picture.

### Added

- **Clips** in the Mac app (⌘L): every screenshot, recording and replay in one window, to watch, trim, share, drag out or
  move to the Trash. Trimming saves a new clip without encoding again and keeps the original.
- **Mini player** (⇧⌘M): a small window over every app and space, which remembers its place.
- **Looks** in Settings › Picture: scanlines, picture tube and handheld, in three strengths. They are drawn over the
  picture, never into it, so screenshots and recordings stay clean.
- **Sharp pixels**: enlarges the picture only by whole numbers, without smoothing, for pixel art.
- **Console profiles**: save the shape, look, colors and sound delay under a console's name, and switch from the controls
  or the menu bar.
- **Sound delay** up to 300 ms, for a TV or projector that shows the picture late. Off by default.
- **Linux update checks:** direct downloads check for a newer release in the background, with a setting to turn
  checks off and download links in the tray and window; the command never checks.
- **plugview for iPad** (not released yet; build it with Xcode, see `ios/README.md`): USB-C iPads with iPadOS 17 or
  later play a UVC capture card through the same zero-copy preview layer as the Mac, with the controls bar, the
  signal watch, screenshots to Photos, picture shapes, a settings sheet and keyboard shortcuts. Recording to Photos
  and instant replay of the last 30 seconds are opt-in in Settings.
- **Instant replay** in the Mac app: turn it on in Settings › Recording and the controls get a replay button (⌘B) that
  plays the last 15, 30 or 60 seconds in a window, where you can save it. It encodes every frame in hardware while it is on,
  so it is off by default and never touches the picture you play.
- **Recording** in the Mac app: a record button in the controls (⌘R; turn it on in the same settings) saves the
  card's picture and sound to `~/Movies/plugview` or a folder you choose, in the quality you choose, and stops on its
  own before the disk fills up. Quitting during a recording finishes the file first. Recording and replay are a
  preview of plugview Pro, free for now.
- **Picture shapes**: 4:3 and 8:7 for retro consoles, 16:10 for the Steam Deck, or the card's own shape. The window
  keeps the shape and full screen letterboxes it, still without copying frames. The Mac remembers the shape for
  each card, and can cut off the black side bars a console sends instead of squeezing the picture.
- **One settings window** (⌘,, the gear in the controls, or the menu bar panel): General, Picture, Sound, Recording,
  Profiles, Shortcuts, Card and About. Every change is saved and applied at once. The menu bar panel keeps the status, device and
  resolution.
- **The volume is remembered** between launches of the Mac app.
- **Spanish.** The Mac and iPad apps and the Linux preview follow the system language (the Windows preview too); the
  console checklists have an official Spanish version that every platform shares. The command stays English.
- **Accessibility**: VoiceOver names and values for every control and announcements for notices, the controls stay up
  while VoiceOver runs, the whole app works from the keyboard (a new Controls menu with M, the arrows, S and R for the
  resolution), Reduce Motion replaces the animations with fades, and muted text gets more contrast with Increase
  Contrast.
- **The Windows preview is now the full app**, not yet tried on a real PC with a card: the Mac's launcher with the brand animations, the controls bar that fades
  while you play (volume, screenshot, resolution with Full-range colors, device, full screen), screenshots in
  Pictures\plugview, the No signal watch with the console checklists, a tray icon that opens plugview when a card is
  plugged in and can start it at login, Narrator and keyboard support. `plugview-app.exe` is the app; `plugview.exe`
  stays the command and opens the same window.
- Local crash evidence for the Mac app (see `docs/DIAGNOSTICS.md`): state changes in the unified log
  (`app.plugview.plugview`), a notice on the next launch when the previous run did not quit normally, and MetricKit
  crash and hang reports saved to `~/Library/Logs/plugview`. Nothing is sent anywhere.

### Fixed

- Unplugging the card while it started could leave the window "playing" a card that was gone, and a terminal run
  never restarted it on replug. It now goes back to waiting.
- Possible crashes when the card disappears mid-start: reading back an invalid frame rate, its format list changing
  between two reads, and configuring a device that is already gone.
- The Mac settings window could open as a thin strip that hid its Done button.

### Security

- The Windows build requires the .NET 10.0.404 SDK, whose native compiler includes the fix for CVE-2026-111497
  (GHSA-p3jp-9v83-76w9).

## [0.4.4] - 2026-10-03

### Added

- **plugview for Linux as a Flatpak.** `plugview-linux-x86_64.flatpak` on plugview.app installs the app on the GNOME
  runtime from Flathub, with only the access it needs: video devices, sound, Pictures/plugview for screenshots and the
  tray. It is the easiest way onto the Steam Deck. From a terminal: `flatpak run app.plugview.plugview --list`.
- The source of each release is published next to it on plugview.app.

### Changed

- Nothing changes on the Mac or Windows in this release; the version moves with the Linux preview.

## [0.4.3] - 2026-10-03

### Added

- **The Linux preview is now the full app.** The launcher with the brand animations, the controls bar (volume,
  screenshot, resolution with Full-range colors, device, full screen) that fades away while you play, screenshots
  in Pictures/plugview, the No signal watch with the console checklists, and a tray icon on KDE, the Steam Deck's
  desktop and GNOME with the AppIndicator extension: close the window to release the card, and plugview opens again
  when a card is plugged in, or at login if you turn that on. `install.sh` in the download adds it to the app grid.
  Started from a terminal, `plugview` is still the command.

### Changed

- Nothing changes on the Mac in this release; the version moves with the Linux and Windows previews.

## [0.4.2] - 2026-10-03

### Added

- **Install and relaunch.** When a new version is out, the menu bar panel updates plugview in place: it downloads
  the new app from plugview.app, checks it against the release (checksum, size, version, code signature), swaps it in
  and reopens. If anything does not check out, the app stays as it was and the panel offers the download instead.
  Until plugview is signed with an Apple Developer ID, macOS asks for camera and microphone access again after each
  update.

## [0.4.1] - 2026-10-03

### Fixed

- Playing felt slow and choppy in 0.4.0: the new signal watch made macOS drop the capture card to 20 fps, which
  tripled the delay (capture to app 17 → 55 ms on a UGREEN 25773). The same happened after taking a screenshot
  since 0.3.0. The card now stays at its full frame rate.

## [0.4.0] - 2026-10-02

### Added

- **plugview for Windows and Linux, as previews.** The same command (`--list`, `--measure`, and a window that plays
  the card with its sound) on Windows 10 2004 or later and on Linux with GTK 4.16 or later. They are early: the
  Windows download is not signed yet, so Windows shows a SmartScreen warning, and neither has the launcher, the
  controls bar or the menu bar icon of the Mac app yet. Reports welcome.
- When the picture stops while the card is still connected (a console changing resolution or waking up),
  plugview says **No signal** instead of showing a frozen frame and reconnects the card by itself; after a few
  tries it lists the console settings to check. A black picture from the start (PlayStation HDCP) or no sound from
  the start (Dolby or surround output) shows what to change on the console. Only when opened as an app; the
  command is unchanged.

### Fixed

- Hand gestures in a game (a thumbs-up, a peace sign) could set off macOS Reactions, confetti or balloons over
  the picture. plugview now starts with reaction gestures off; you can still turn them on in Control Center.
- `--mode` accepted malformed values such as `1920x1080@@60` or `+1920x1080@60`. `--mode` and
  `--volume` now take plain digits only.

## [0.3.1] - 2026-10-02

### Changed

- Update checks read plugview's own release feed, `https://plugview.app/releases/latest.json`, instead of
  GitHub, and **Download** fetches the new app directly. Releases are published to plugview.app.
- A card found by the app plays right away instead of after the 2.8 s plug-in intro (the picture is up in
  about 0.2 s). The intro now plays in a small banner over the live picture.
- A replugged card starts once, with sound, instead of silent and then restarted: plugview waits up to a
  second for the card's audio input, which appears about half a second after its video.

### Fixed

- Unplugging the card while it played could crash plugview on macOS 27. The card's audio input now keeps the
  macOS default buffer; playback keeps the short one.
- After unplugging the card, the window could stay black instead of showing the start screen again.
- No more "capture stopped … Restarting…" lines after the card is unplugged.

## [0.3.0] - 2026-10-01

### Added

- A menu bar icon (app launch only) that shows whether a card is waiting, ready, or playing, with a panel for the
  status, the video choices, and the settings below.
- Closing the window releases the capture card and keeps plugview in the menu bar; plugging a card in opens the
  window and plays. Both can be turned off. Launch at login.
- Resolution and frame rate: pick any mode the card offers, or Automatic (the smoothest, as before). The choice is
  remembered per card. The terminal command keeps always using the best mode.
- Update check: once a day, and from **Check for Updates…** in the app menu, plugview asks GitHub for the latest
  release and offers the download. It can be turned off; it is plugview's only network request.
- About plugview, Settings… (⌘,), Hide, and Close (⌘W) in the menus.
- Screenshots: `S` or the camera button saves the current frame at full resolution as a PNG in
  `~/Pictures/plugview`, with a notice to show it in Finder.
- Full-range colors, per card, for cards that send washed-out video (gray blacks).
- View menu: Actual Size (⌘0), Zoom In (⌘+), Zoom Out (⌘-), and Keep on Top (⌥⌘T, remembered).
- `--mode WxH@fps` picks the capture mode from the terminal (also for `--measure`); `--list` shows each video
  device's modes.
- The app says when it plays without sound because microphone access is off, with a button to System Settings.

### Changed

- Easier controls bar: every button is 32 points tall and lights up on hover, the volume responds to a click or
  drag anywhere on its track and to scrolling over the bar, and the speaker icon follows the volume.
- Smoother motion: the controls rise and fade in, the launcher screens crossfade, and the launcher fades out to
  reveal the video instead of cutting to it.
- The display stays awake only while the window is open.

## [0.2.0] - 2026-10-01

plugview is now also a Mac app. Typed in a terminal, the command behaves exactly as in 0.1.0.

### Added

- `plugview.app`, installed with `brew install --cask plugview/tap/plugview` or downloaded as
  `plugview-macos-app.zip`. It has its own icon and links the `plugview` command into Homebrew's `bin`, so the
  terminal command keeps working. The command-only formula stays available.
- Opened from Finder or the Dock instead of a terminal, plugview shows a launcher window: it explains the camera
  and microphone permissions before macOS asks, and if camera access is refused it says how to turn it back on,
  with a button that opens the right System Settings page. Typed in a terminal, plugview behaves as before.
- The window now uses the plugview look: dark title bar, Geist fonts, the connector animation while waiting for
  a card, and the plug-in animation when one is found (Play starts it right away). Reduce Motion stops them.
- No title bar over the video: moving the mouse shows the window buttons and a controls bar (mute, volume,
  full screen, capture device), which fade out when the mouse rests. The video can be dragged to move the window.
- Opened as an app with several capture devices connected, plugview lets you pick one and remembers it.

### Changed

- The bundle identifier is now `app.plugview.plugview` (was `io.github.mauricioleon54.plugview`). The saved
  window size and position and the chosen capture device carry over once.

### Fixed

- After unplugging and replugging the capture card, sound now comes back: the card's audio input appears a
  moment after its video, and plugview adds it as soon as it does.
- The window's status messages ("Waiting for a capture device…") were invisible in light mode.
- When a capture device fails to start, the window now says why instead of pointing to the terminal.

### Known limitations

- The app is not notarized yet: the first time it opens, macOS blocks it until you click **Open Anyway** in
  System Settings › Privacy & Security, and each update asks for camera and microphone access again. Until
  the app is approved, macOS also stops the `plugview` command installed with it.

## [0.1.0] - 2026-10-01

First public release.

### Added

- Live view of a USB capture device in a resizable window that keeps the video's aspect ratio and remembers
  its size and position; full screen with `-f` or `F`.
- Automatic format choice: smooth frame rate first, then resolution, then the card's native pixel format
  (packed 4:2:2), so 1080p60 wins over 4K30.
- Sound from the card's own audio input, with mute (`M`) and volume (`↑` `↓`, `--volume`).
- Plug and play: attaches when the card appears, re-attaches after unplugging or a capture error
  (e.g. after the Mac wakes from sleep).
- Keeps the display awake while playing with a controller.
- `--list` to show detected devices; `--device` and `--audio` to pick them by name or ID.
- `--measure` to report the delivered frame rate, capture latency, and playback-device latency, with advice.
- Window title shows the device; the subtitle shows the running mode and audio source.

### Performance

- Frame rate stays locked at the chosen mode. Without this, macOS silently ran MS2130-based cards at 20 fps;
  capture-to-app latency dropped from 56 ms to 18 ms.
- Card audio and playback use 128-frame Core Audio buffers (card capture latency 12.4 ms → 4.3 ms,
  MacBook speakers 27 ms → 19 ms).
- Capture runs at the highest scheduling priority and is marked latency-critical, which keeps App Nap
  and timer coalescing away from it.

[Unreleased]: https://github.com/plugview/plugview/compare/v0.5.0...HEAD
[0.5.0]: https://github.com/plugview/plugview/compare/v0.4.4...v0.5.0
[0.4.4]: https://github.com/plugview/plugview/compare/v0.4.3...v0.4.4
[0.4.3]: https://github.com/plugview/plugview/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/plugview/plugview/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/plugview/plugview/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/plugview/plugview/compare/v0.3.1...v0.4.0
[0.3.1]: https://github.com/plugview/plugview/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/plugview/plugview/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/plugview/plugview/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/plugview/plugview/releases/tag/v0.1.0
