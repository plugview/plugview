# Performance

plugview's goal is the lowest delay between the console and your eyes and ears. This page records what
plugview does about it, the measurements behind each choice, and what only you can change.

## Where the delay comes from

```
console → capture card → USB → driver → plugview → compositor → display
                                └── what plugview controls ──┘
```

The card (encoding, buffering) and the display (refresh rate, processing) add delay that software cannot
see or change. Everything between the driver and the compositor is tuned below.

## What plugview does

| Choice | Why | Measured effect (UGREEN 25773, MS2130 chip, M5 Pro) |
| --- | --- | --- |
| Draw with `AVCaptureVideoPreviewLayer` | Frames go from the driver straight to the GPU compositor; no copy, no CPU pass. | ~4 % CPU at 1080p60 |
| Keep the device locked until the session runs | `AVCaptureSession.startRunning()` otherwise resets the frame rate to the device default. | 20 → 60 fps; capture → app 56 → 18 ms |
| Prefer the card's native packed 4:2:2 format (`yuvs`/`2vuy`) | `420v` makes macOS convert every frame. | 22.7 → 18.0 ms, ~17 % less CPU |
| Prefer smooth frame rates (≥ 50 fps) over resolution | 1080p60 feels faster than 4K30. | — |
| 128-frame Core Audio buffer on playback | macOS defaults to 512 frames (10.7 ms at 48 kHz). 64 frames caused spikes. | Speakers 27 → 19 ms |
| Card input keeps the default buffer | Resizing it (12.4 → 4.3 ms) crashed plugview inside Core Audio when the card was unplugged while playing on macOS 27. | Card audio 4.3 → 12.3 ms, still ahead of the ~20 ms video |
| `userInteractive` capture queue and `latencyCritical` activity | Keeps App Nap and timer coalescing away from capture. | Not measured separately |
| Display sleep disabled while the window is open | A controller is not keyboard/mouse input. | — |
| Screenshot and signal-watch output always connected | Its frames are dropped at once unless a screenshot or the signal watch asks for one. It is never switched on and off: enabling a connection reconfigures the running session, and macOS then resets the card to its default 20 fps. 0.3.0–0.4.0 did switch it, so a screenshot (and, in 0.4.0, the signal watch twice a second) left the card at 20 fps. | Switching: 60 → 20 fps, capture → app 17 → 55 ms. Always connected: 60 fps, 17.4 ms, about 0.2 % more CPU |
| Full-range colors is opt-in | A Core Image filter on the preview layer, applied by the window server on the GPU. | Off by default; not measured |

The buffer and scheduling changes apply to plugview's process only, and macOS undoes them when plugview exits.

## Windows and Linux

The previews follow the same rules with each system's own path. Their effect is not measured on Windows or Linux
hardware yet; numbers will land here as they are.

| | Windows | Linux |
| --- | --- | --- |
| Video | Media Foundation source reader → Direct3D 11 video processor → flip-model swap chain | `v4l2src` (dmabuf when the card allows) → `gtk4paintablesink` in GTK's graphics offload, the video on its own subsurface |
| Compressed cards | Media Foundation's decoder | `vajpegdec` (VA-API) when the system has it, else `jpegdec` |
| Sound | WASAPI, with drift correction against the card's clock (tested over 2 h at ±300 ppm in the core tests) | PipeWire or PulseAudio on the card's clock, 20 ms buffers |
| Signal watch | samples a 64×36 frame twice a second (not run on hardware) | one frame every 0.5 s through a pad probe, sound level from a `level` element |

The Linux pipeline was measured once on a Mac through AVFoundation (GStreamer's macOS source standing in for V4L2,
UGREEN 25773): 60 fps, capture → app 17.4 ms median, audio 11.5 ms, close to the Mac app's 17–23 ms. The Flatpak
adds no step to that path: it reads `/run/udev` to list cards and watches `/dev` for cards being plugged in.

## Measure your setup

```sh
plugview --measure
```

Sample output:

```
Video    UGREEN 25773 · 1920×1080 · uncompressed 4:2:2 (native)
         device set to 60.0 fps, delivered 60.0 fps (271 frames)
         frame interval  median 16.7 ms · p95 16.7 ms · worst 16.7 ms
         capture → app   median 20.3 ms · p95 21.6 ms · worst 22.1 ms
Audio    UGREEN 25773
         capture → app   median 12.3 ms · p95 12.4 ms · worst 13.5 ms
Output   MacBook Pro Speakers · reports 19.3 ms
Display  100.0 Hz

To lower latency:
  • The display runs at 100 Hz, not a multiple of 60 fps, so frames are shown for uneven times. …
```

- **delivered fps** below the mode's rate means the card or the USB link can't keep up.
- **capture → app** is the time from the driver's capture timestamp until the frame reaches plugview.
- **Output** is the latency the playback device reports to Core Audio. Bluetooth is far higher than it reports.

## Measure glass to glass

To include the card and the display, film both screens with a phone in slow motion (240 fps):

1. Put the console's own screen (Switch handheld, or a TV on an HDMI splitter) next to the Mac.
2. Record both while pressing a button that causes an instant change.
3. Step through the video and count frames between the two screens reacting. At 240 fps, one frame is 4.2 ms.

## What only you can change

1. **USB 3 port, no hub.** USB 2 forces compressed formats and lower frame rates.
2. **Full screen.** A windowed app shares the compositor with every other window.
3. **Wired audio.** Bluetooth headphones add 100–300 ms.
4. **Refresh rate.** Use a multiple of the game's frame rate (60 or 120 Hz for 60 fps). At 100 Hz, 60 fps frames
   are shown for 10 or 20 ms in turn, which looks uneven.
5. **Close other capture apps.** OBS, Zoom, or a browser using the card compete for it.

## Ideas that were evaluated

- **Drawing frames with Metal or `AVSampleBufferDisplayLayer`** instead of the preview layer. This could
  save up to one display frame, but only a glass-to-glass test can prove it. Contributions with such a
  measurement are welcome.
- **Audio buffers below 128 frames.** 64 frames produced irregular 13 ms spikes on the test card.

### Recording quality must be set before the session runs

Measured on a UGREEN 25773 at 1080p60 (2026-12-31): calling `setOutputSettings` on the movie output of a running session
resets the card to 20 fps, in the file and on screen, as enabling a connection does. The quality is now part of the
session's configuration, and every setting records at 60 fps. Against 0.4.4, 12 alternating `--measure` runs each:
capture → app median 24.1 ms (0.4.4: 24.6 ms), 60.0 fps delivered. App CPU while playing: 6.0–6.5 % with or without a look
(0.4.4: 7.2 %), 7.5 % with the record output attached, 12.3 % with the sound delay on.

The encoders' bit rates were checked on moving 1080p60 video from the same card. The movie output needs the real frame rate
next to the bit rate, or it plans for 30 fps (Small came out at 15 Mb/s instead of 8). Now: Small 8.0, High 24.7, Automatic
23.7 Mb/s. Instant replay has a cap per second as well as an average, because busy scenes reached 35 Mb/s in memory: 11 to
16 Mb/s now, never over 24. Every file had 60.00 fps with no gap over 16.7 ms.

Longer checks on the same card (2026-12-31): a 7-minute recording with a 60-second replay kept had 60.00 fps with no gap, and
memory stayed at 252 to 260 MB. The sound delay held 100 ms for 70 seconds and 300 ms for 30 seconds of card audio without
a skipped or missing buffer after the start. Known limit: entering or leaving full screen during a recording loses 0.1 to
0.2 seconds of it while macOS animates; the mini player loses nothing.

### Card to screen and card to speakers

`--measure` stops when a frame reaches the app. These numbers go to the end of plugview's own work: a second reader of the
card compared each frame with plugview's window as macOS displayed it, and the card's sound with what the app handed to the
speakers (UGREEN 25773, 1080p60, iPhone as the source, 2026-12-31).

| | 0.4.4 | Now |
| --- | --- | --- |
| Frame on screen, after it arrives from the card | 100 to 115 ms | 5 to 15 ms |
| Sound out of the app, after the card captured it | about 124 ms | 27 to 33 ms |

- **Cause.** With the picture and `AVCaptureAudioPreviewOutput` in one session, macOS holds the picture back to meet its own
  slow sound output. Without sound the old build showed frames in 5 to 10 ms.
- **Fix.** The sound has its own session and `CardSoundPlayer`: an `AVAudioEngine` with 10 ms waiting. Its speed changes by at
  most 0.4 % to follow the card's clock, so nothing is skipped; the wait settled at 10.0 ms with no hole. Right after a start
  up to 60 ms can wait, which the speed change removes within about 15 seconds.
- **Unchanged** with the recorder and the replay attached (10 to 15 ms, 27.5 ms). A delay of 200 ms chosen in Settings measured
  229.5 ms.
- **Sharp pixels.** The preview layer smooths what it enlarges whatever its `magnificationFilter` says, so this option shows
  the card's buffers in a plain layer: every 2×2 block at 720p on a 1440p screen is one color, and frames still reach the screen
  in 10 ms.
- **Not measured:** the card's own delay before USB, the source's, and the display's and speakers' after plugview.
- **Memory** grows about 2 MB a minute while playing, in 0.4.4 too: macOS's capture thread keeps strings for every frame it
  registers for display. A restart of plugview frees it.

Disconnects with the separate sound session: macOS was asked to re-detect the card (`USBDeviceReEnumerate`) 17 times, some 1.5 to
3 seconds apart and 4 during a recording with the replay on. plugview came back every time in the same process, and each
recording was saved up to the disconnect.

With the screen locked, macOS stops taking frames from a session that shows a picture (`--measure`, which shows none, still gets
60 fps). A recording that runs then gets no frames until the screen is unlocked, and one cannot start.
