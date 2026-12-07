# plugview for iPad

A SwiftUI app for iPad only that links `PlugviewCore`, `PlugviewUI` and `PlugviewCapture` from the root package, lists
`.external` capture devices (UVC cards on USB-C iPads, iPadOS 17+), and plays the chosen one through an
`AVCaptureVideoPreviewLayer`, zero-copy like the Mac. Phase 7.0 was the spike; 7.1 made it the app: the Mac's
controls bar (volume, mute, screenshot to Photos, resolution and frame rate, device), toasts, the signal watch
("No signal", reopen, console checklist), fit or fill (double-tap or pinch), saved settings, and the screen stays
awake while playing.

Opt-in in Settings, because both are attached only when the card starts: **recording** (HEVC with the card's sound
to Photos, or to Files › plugview › Recordings when Photos refuses it; it stops before the iPad runs out of space)
and **instant replay** (the last 30 seconds kept in memory, played back and saved to Photos). The app follows the
system language, English or Spanish (`plugview/es.lproj` holds the permission prompts; the rest is shared with the
Mac in `PlugviewUI`).

| File | What it does |
| --- | --- |
| `plugview/PlugviewApp.swift` | App entry; registers the Geist fonts |
| `plugview/PlayerView.swift` | Shared `LauncherView` until playing, then the preview layer with controls, toasts and signal notices; tap, double-tap and pinch |
| `plugview/PlayerModel.swift` | Drives the shared launcher, controls and `SignalMonitor` from permissions, hot-plug and the user |
| `plugview/PlayerSettings.swift` | Saved device, volume, mute, fit or fill, shape, playback options, mode per device |
| `plugview/SimulatorDemo.swift` | Simulator only: `-demo <state>` (and `-landscape`) shows each screen with a test pattern, since the simulator has no capture devices |
| `../Sources/PlugviewUI/SettingsView.swift` | The settings sheet (gear in the controls bar, or ⌘,): shape, fill, playback, card facts, about |
| `../Sources/PlugviewCapture/MobileCaptureSession.swift` | The iPadOS `CaptureSession`: same calls as the Mac's; card audio into `AVAudioEngine` |
| `../Sources/PlugviewCapture/MovieRecorder.swift`, `ReplayBuffer.swift` | Recording to Photos and the instant replay buffer |
| `plugview.xcodeproj` | Hand-written, minimal: one app target, a synchronized `plugview/` folder (new files are picked up without editing the project) and a local reference to the root package |

Why a hand-written project: no project generator (XcodeGen, Tuist) is installed and the repo has no third-party
tools. With a synchronized folder the project file never needs editing for new sources, so it stays small.

## Build

```sh
cd ios
xcodebuild -project plugview.xcodeproj -scheme plugview-ipad -destination 'generic/platform=iOS Simulator' build
xcodebuild -project plugview.xcodeproj -scheme plugview-ipad -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

The scheme is `plugview-ipad` because the root package already has a `plugview` scheme (the Mac command). The
simulator has no capture devices, so it only shows the waiting screen.

## Run it on your iPad (free personal team)

1. Open `ios/plugview.xcodeproj` in Xcode. Sign in under Xcode › Settings › Accounts with your Apple ID.
2. Select the `plugview-ipad` target › Signing & Capabilities › Team: your "(Personal Team)". If the bundle id
   `app.plugview.plugview.ipad` is refused, change it to something unique (e.g. add your initials); do not commit that.
3. Connect the iPad by cable, enable Developer Mode on it (Settings › Privacy & Security › Developer Mode, restart).
4. Pick the iPad as the run destination and press Run. First time: on the iPad, Settings › General › VPN & Device
   Management › trust your developer certificate.
5. Free provisioning expires after 7 days: run it from Xcode again to re-sign. When the iPad is far from the Mac,
   a Linux host on its network can install and open each re-signed build over Wi-Fi: see
   [WIRELESS-REFRESH.md](WIRELESS-REFRESH.md).

Logs: Xcode's console, or Console.app filtered on subsystem `app.plugview.plugview.ipad`. Every format the card
offers is logged as `format N: 1920×1080 @ 60 fps yuvs native`, then the active one.

## Hardware checklist (the spike's "Done when")

Use the UGREEN 25773 and a 1080p60 source. Keep the numbers with the card, iPad and plugview version.

1. Plug the card: it appears in the launcher (state `ready (1)`). Tap Play. Note the device name.
2. Formats: copy the `format N` lines and the `active format` line from the log. Is 1920×1080 @ 60 offered, and
   in which encoding (`yuvs`/`2vuy` native, `420v` converted, MJPEG compressed)?
3. 1080p60: judge smoothness by eye (the spike's fps meter was removed in 7.1; the frame grabber is now always
   connected, as on the Mac, for screenshots and the signal watch).
4. Lag by eye or by camera: film a stopwatch on the source and the iPad side by side (slow-motion video), compare
   with the Mac (`plugview --measure` numbers in `docs/PERFORMANCE.md`).
5. Audio: does the log list a USB audio input (`audio inputs: ... [USBAudio]`)? Is there sound from the speaker?
   Is it in sync, and does the lag grow over 10 minutes (no drift control yet)? Without card audio the log says
   `no USB audio input`. Try with headphones too.
6. MJPEG: if a second card (or a 4K mode) is MJPEG only, does it play, and at what fps?
7. Stage Manager: open another app next to plugview. Does the picture keep playing, or freeze (log: `session interrupted`)? Resize the window; rotate the iPad.
8. Background: go Home, wait 10 s, come back. Does play resume by itself? Note the `scene phase` and interruption
   lines in the log.
9. Replug: unplug while playing (back to waiting), plug again (ready), Play. Repeat 5 times; note any failure.
10. Go/no-go note: audio works or not, MJPEG cards usable or not, any blocker.

## What is unverified

- That iPadOS lists the UGREEN 25773 as `.external` and offers its 1080p60 format; that `lockFormat` (written for
  MS2130 cards on macOS) keeps 60 fps on iPadOS.
- All audio: that the card shows up as a `USBAudio` input port, that the shared audio capture device follows
  `preferredInput`, the Int16 → Float32 conversion, and the 5 ms IO buffer. If the card is not a USB audio input,
  the app plays no sound rather than the iPad microphone, by design.
- `isMultitaskingCameraAccessEnabled` behavior in Stage Manager, background behavior, and orientation of the picture
  (the preview connection's rotation is left at its default).
- 7.1, unverified on hardware: the controls bar under touch (sizes, auto-hide), the screenshot to Photos, mode
  changes restarting the card, the signal watch's reopen after an HDMI replug, and its cost on the iPad (the Mac
  measured about 0.2 % CPU with no latency change for the always-connected frame grabber).
- Not done yet: an onboarding screen (iPadOS asks for each permission directly), the color-range fix (iPadOS layers
  take no Core Image filters), the fps meter.
