# plugview behavior spec

plugview runs on macOS, Windows and Linux, each built natively. No code is shared between them, but this behavior
is: every port must produce the same results for the same input. The macOS app is the reference. Its tests read
the fixtures in this folder, so a change here fails `make check` until the Swift code follows, and the other ports
fail their own checks the same way.

Change behavior here first, then in every port.

Also here:

- [known-issues.md](known-issues.md): what goes wrong for people with capture cards on each platform, from user
  reports, and what plugview does about each problem.
- [hardware-test-plan.md](hardware-test-plan.md): the checks only a person with a card and a console can do.
- [parity.md](parity.md): every Mac feature and brand element, and where Windows and Linux stand.

## Fixtures

Each file in `fixtures/` holds cases for one pure function of the Mac's `PlugviewCore`. A port loads the file in
its tests, runs every case and compares the result exactly, unless the file gives a `tolerance`.

| File | Function (Swift name) | Covers |
| --- | --- | --- |
| `device-selection.json` | `playableVideoDevices`, `selectVideoDevice`, `selectAudioDevice`, `preferredFirst`, `shouldAutoPlay` | Which capture device plays, which audio input belongs to it, and when the app plays by itself |
| `video-modes.json` | `bestModeIndex`, `pickableModes`, `modeIndex`, `ModeChoice`, `VideoMode.summary` | Picking the capture mode, the resolution menu, and the saved mode key `1920x1080@60` |
| `launcher.json` | `nextLauncherState` | The launcher state machine |
| `command-line.json` | `parseCommand` | Every option and the exact error messages |
| `release-feed.json` | `ReleaseFeed.update` | The update check, including the download host rules |
| `versions.json` | `isVersion(_:newerThan:)` | Version comparison |
| `latency-advice.json` | `latencyIssues` | What `--measure` flags. Each port words the advice for its own hardware |
| `percentile.json` | `percentile` | Nearest-rank percentiles in `--measure` |
| `tuning.json` | `Tuning` | Timings every port uses (controls fade-out, volume step, card-audio wait, update interval) |
| `capture-tools.json` | `screenshotFileName`, `LimitedRangeExpansion` | Screenshot file names and the full-range color fix |
| `easing.json` | `CubicBezier`, `Keyframes` | The brand animations' timing curves (CSS `cubic-bezier` semantics) |
| `signal-watch.json` | `signalWatch`, `isBlackFrame`, `signalHints` | Reopening a card whose frames stopped; black-picture and no-sound hints |
| `card-quirks.json` | `CardAudioQuirks` (Windows) | Cards whose audio is not what they declare, and how to read it |
| `brand.json` | Palette, mark geometry, animation keyframes | The brand kit in numbers: every platform draws from it, and its tests compare its constants to it |

Conventions:

- `description` names the rule a case checks. Use it as the test's failure message.
- Devices and failures are defined once at the top of a file and named by key in its cases.
- Enum values use the Swift case names: transports `usb`, `builtIn`, `virtual`, `wireless`, `other`; encodings
  `native`, `converted`, `compressed`; permissions `camera`, `microphone`.
- `null` means absent (no query, no expected device, unknown measurement). In `command-line.json` a missing option
  keeps its value from `defaults`. In `latency-advice.json` a case's `facts` override `healthy`.
- Name matching ignores case (`"VIRTUAL"` matches `Streaming Virtual Camera`); unique IDs match exactly.
- Numbers are the values shown to people: frame rates in a mode key are rounded, so 59.94 fps is `@60`.

Four rules that standard libraries disagree on, so every port implements them itself:

- **Rounding is half away from zero** (Swift `rounded()`, Rust `f64::round`). C#'s `Math.Round` rounds halves to
  even by default; pass `MidpointRounding.AwayFromZero`.
- **Typed numbers are ASCII digits only** (`--volume`, `--mode`, version parts): no sign, no spaces, no decimal
  point. Most `parse` functions accept `+40` or ` 40`.
- **Download URLs** must use the `https` scheme and the host `plugview.app`, both compared ignoring case; user info,
  subdomains and a trailing dot are other hosts.
- **An update's checksum** is kept only when it is 64 hexadecimal characters (stored lowercase) and its size only
  when positive; otherwise both are `null`, and the app offers the download instead of installing it.

The brand's colors, mark geometry and animation keyframes are in `brand.json`, taken from the brand kit
(`plugview-design/*.svg`, kept outside this repository); `easing.json` pins down how its curves are evaluated.

## Rules the fixtures cannot check

### Command

- Same options, help layout and messages on every OS. Errors go to standard error as `plugview: <message>`, then
  `Run 'plugview --help' for usage.`
- Exit codes: `0` success; `64` bad arguments (sysexits `EX_USAGE`); `1` when playback or `--measure` cannot start
  (no device, no camera permission).
- `--list` prints this layout, with `(none)` under an empty section and the transport's case name in brackets:

  ```
  Video devices:
    USB3.0 Video  [usb]  id: <uniqueID>
      modes: 1920x1080@60, 1280x720@60

  Audio inputs:
    USB Digital Audio  [usb]  id: <uniqueID>
  ```
- `--measure` prints the Mac's report layout. The advice text names the platform's own hardware ("the PC speakers").

### How a port describes devices

`DeviceInfo.transport` decides auto-selection, so each port must classify devices the same way:

| Transport | macOS | Windows | Linux |
| --- | --- | --- | --- |
| `usb` | external USB camera device | device on the USB bus, not part of the PC's enclosure | V4L2 device whose parent is a USB device on a removable port |
| `builtIn` | built-in camera, microphone | camera or microphone in the enclosure (panel location set), even if wired over internal USB | V4L2 or ALSA device on a fixed (non-removable) port: laptop webcams are USB inside |
| `virtual` | DAL/CMIO virtual camera | software or virtual camera (no physical bus) | `v4l2loopback` and other virtual drivers |
| `wireless` | Continuity Camera | phone camera (Phone Link) | network or phone camera |
| `other` | Thunderbolt, PCIe | PCIe capture cards | PCIe capture cards |

`modelID` groups the video and audio halves of one card, so `selectAudioDevice`'s same-model rule pairs them:

- macOS: the AVFoundation model ID.
- Windows: the device's `ContainerId`, which is shared by every function of one physical device.
- Linux: the sysfs path of the parent USB device, shared by the V4L2 node and the ALSA card.

### Keys in the window

| Action | macOS | Windows | Linux |
| --- | --- | --- | --- |
| Toggle full screen | `F`, `⌃⌘F` | `F`, `F11`, `Alt+Enter` | `F`, `F11` |
| Leave full screen | `Esc` | `Esc` | `Esc` |
| Mute / unmute | `M` | `M` | `M` |
| Save a screenshot | `S` | `S` | `S` |
| Volume ±10 % | `↑` `↓` | `↑` `↓` | `↑` `↓` |
| Record / stop | `⌘R` | — | — |
| Instant replay | `⌘B` | — | — |
| Clips | `⌘L` | — | — |
| Mini player | `⇧⌘M` | — | — |
| Actual size / bigger / smaller | `⌘0` `⌘+` `⌘-` | `Ctrl+0` `Ctrl+=` `Ctrl+-` | `Ctrl+0` `Ctrl+=` `Ctrl+-` |
| Keep on top | `⌥⌘T` | `Ctrl+Shift+T` | `Ctrl+Shift+T` |
| Settings | `⌘,` | `Ctrl+,` | `Ctrl+,` |
| Close window | `⌘W` | `Ctrl+W` | `Ctrl+W` |
| Quit | `Q`, `⌘Q` | `Q`, `Ctrl+Q` | `Q`, `Ctrl+Q` |

Minimize uses the system's own shortcut. Scrolling over the controls bar changes the volume; moving the wheel or
trackpad up is always louder, whatever the system's scroll direction.

### App behavior

- **Launch mode.** Opened from the desktop (Start menu, app grid, Dock), plugview shows the launcher window.
  Started from a terminal, it is the command and behaves exactly as the Mac's. Windows: the Start menu entry and the
  `plugview` console alias are two executables. Linux: the desktop entry passes a launcher marker that the port
  removes before `parseCommand`.
- **Remembered choices.** The picked device is remembered by `uniqueID`; the capture mode is remembered per device
  as its `ModeChoice` key. Volume is not remembered.
- **Screenshots.** `<Pictures>/plugview/<screenshotFileName>`: `~/Pictures` on macOS, the Pictures known folder on
  Windows, `XDG_PICTURES_DIR` on Linux.
- **Closing the window** releases the card, so its light goes off. With the tray or menu bar icon on, the app keeps
  waiting there; otherwise it quits.
- **The display stays awake** while video plays; a game controller is not keyboard or mouse input.
- **Updates.** Store and Flathub builds leave updates to the store and never read the feed. Direct downloads read
  `https://plugview.app/releases/latest.json` at most once per `updateCheckIntervalSeconds`, with their platform
  (`macos`, `windows`, `linux`) and kind (`app`, `cli`, `flatpak`). Architectures are `universal`, `x86_64` and
  `arm64`.

### Signal watch and picture help

While a card is open, each port ticks `signalWatch` a few times a second (`signal-watch.json`):

- **Frames stop** while the card is still connected (a console changing resolution, waking, or an HDMI replug):
  after `noSignalAfterSeconds` the window shows "No signal" over a black background, never a frozen frame, and
  reopens the card at once, then after each `reopenBackoffSeconds` wait. After `signalHelpAfterAttempts` it also
  shows the console checklist below. A frame resets the attempts.
- **Black frames since the start** (`isBlackFrame` on a sampled frame, off the display path, and no picture seen
  yet) for `blackPictureSeconds` show the black-picture help. **Digital silence since the start** (no sound heard
  yet) with a picture for `silentAudioSeconds` shows the sound help. A dark scene or a quiet menu after the picture
  or the sound has appeared never counts, and each hint shows once per start. Only one hint shows at a time.
- Sampling never touches the display path: at most one small frame every half second, measured with `--measure`.

The text is the same on every platform (menu names are the consoles' own; check them on hardware before a release):

**No picture: black screen**
- PlayStation 5: Settings › System › HDMI › turn off **Enable HDCP**. PlayStation 4: Settings › System › turn off
  **Enable HDCP**. PlayStation 3 always protects its HDMI output and cannot be captured over HDMI.
- Set the console to **1080p** (cards with 4K passthrough still capture at most 1080p or 1440p).
- Turn off **120 Hz** and **VRR** output on the console.
- Nintendo Switch: it must sit in its dock. Switch Lite has no video output.
- Unplug the HDMI cable from the card and plug it back in.

**No game sound**
- PlayStation 5: Settings › Sound › Audio Output › Audio Format (Priority) › **Linear PCM**.
- Xbox: Settings › General › Volume & audio output › HDMI audio › **Stereo uncompressed**.
- Nintendo Switch 2: set TV sound to **Stereo**.
- Unplug headphones from the controller or the console: game sound then goes back to HDMI.

**Español** (the apps' Spanish text; the Spanish console menu names must be checked on hardware before a release,
like the English ones):

**Sin imagen: pantalla negra**
- PlayStation 5: Configuración › Sistema › HDMI › desactiva **Habilitar HDCP**. PlayStation 4: Configuración ›
  Sistema › desactiva **Habilitar HDCP**. La PlayStation 3 siempre protege su salida HDMI y no se puede capturar por
  HDMI.
- Pon la consola en **1080p** (las capturadoras con passthrough 4K igual capturan como máximo 1080p o 1440p).
- Desactiva la salida de **120 Hz** y **VRR** en la consola.
- Nintendo Switch: debe estar en su dock. La Switch Lite no tiene salida de video.
- Desconecta el cable HDMI de la capturadora y vuelve a conectarlo.

**Sin sonido del juego**
- PlayStation 5: Configuración › Sonido › Salida de audio › Formato de audio (prioridad) › **Linear PCM**.
- Xbox: Configuración › General › Volumen y salida de audio › Audio HDMI › **Estéreo sin comprimir**.
- Nintendo Switch 2: pon el sonido de la TV en **Estéreo**.
- Desconecta los audífonos del control o de la consola: el sonido del juego vuelve al HDMI.

### Card audio

- **Play it at once**, on the system's default output, and follow that output when it changes (headphones plugged
  in). Never require "Listen to this device" or a monitoring setting. Shared mode only, never exclusive.
- **Hold the delay.** The card's clock and the speakers' clock differ by up to a few hundred ppm, so a fixed buffer
  slowly fills (sound lags the picture) or drains (crackles). Each port keeps the buffer at a small target with a
  rate correction of at most 1000 ppm, drops to the target after a stall, and refills after an underrun. PipeWire
  does this itself (adaptive resampling); Windows uses `AudioDriftController`; the Mac uses `SoundQueue`, which may
  correct up to 4000 ppm (7 cents) to shed what piles up at a start instead of dropping it.
- **Never let the sound hold the picture back.** On the Mac, sound and picture in one capture session cost the picture
  about 95 ms (`docs/PERFORMANCE.md`); they run in separate sessions.
- **Card quirks** (`card-quirks.json`) apply only where the system does not already fix them: the MS2109's
  96 kHz mono is read as 48 kHz stereo on Windows; Linux 5.9+ fixes it in the kernel. Whether macOS needs it is
  checked in the hardware test plan.
- Never delay the video to match the audio by default.
