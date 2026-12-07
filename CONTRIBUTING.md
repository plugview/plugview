# Contributing to plugview

Thanks for helping. plugview stays small on purpose: one job (show a capture device with the least delay),
Apple frameworks only, no third-party dependencies. Changes that keep it that way are the easiest to merge.

## Setup

You need macOS 14 or later and Xcode 16.4 or later (or its Command Line Tools). CI tests the oldest and newest toolchains.

```sh
git clone https://github.com/plugview/plugview.git && cd plugview
make check      # what CI runs: strict lint, warnings-as-errors build, tests
swift run plugview --list
```

| Command | What it does |
| --- | --- |
| `make build` | Release build into `.build/release/plugview` |
| `make test` | Unit tests |
| `make lint` | `swift format lint --strict` |
| `make format` | Rewrites files with `swift format` |
| `make check` | Lint + strict build + tests, same as CI |
| `make install` | Installs to `~/.local/bin` (`PREFIX=/usr/local` with `sudo` for all users) |
| `make uninstall` | Removes the installed command |
| `make app` | Universal, ad-hoc signed `plugview.app` in `.build/dist` |
| `make dist` | Two universal release archives in `.build/dist`, each with its SHA-256: the command tarball and the app zip |
| `make icon` | Regenerates `AppIcon.icns` from the brand kit (needs `rsvg-convert` and ImageMagick) |
| `make version` | Prints the version from `Constants.swift` |
| `make clean` | Deletes `.build` |

### Windows and Linux

The Windows and Linux apps are being built in `windows/` (C# / .NET 10) and `linux/` (Rust). Both build and test
on any OS; the Linux app needs GTK 4.16+, libadwaita and GStreamer development files (see `linux/README.md`):

```sh
cd linux && cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo test
cd windows && dotnet format Plugview.slnx --verify-no-changes && dotnet test --solution Plugview.slnx
```

### iPad

The iPad app in `ios/` is an Xcode project that links the root package's modules. Build it with `xcodebuild` and
the `plugview-ipad` scheme; [`ios/README.md`](ios/README.md) has the commands and how to run it on your own iPad.
`make lint` covers its Swift files too.

## Project layout

```
Sources/
  PlugviewCore/           Pure Swift, no Apple media frameworks; unit-tested
    Constants.swift         Version and every tuning value, each with the measurement behind it
    CommandLine/            Argument parsing and --help text
    Selection/              Which video device, audio input, and format to use
    Measurement/            Percentiles and the advice --measure prints
    Launcher/               Launcher states, device preference and the signal watch
    Settings/               Saved settings, color range and the release feed
    Picture/, Replay/       Picture shapes and the instant replay window
    Diagnostics/            The run marker that detects an unclean exit
    Text/                   Small text helpers (elapsed time, whole numbers)
  PlugviewCapture/        AVFoundation and Core Audio: capture session, device discovery, format locking,
                          audio buffers, permissions, --measure
  PlugviewUI/             SwiftUI launcher shown when plugview is opened as an app: states, onboarding
    Brand/                  Palette, fonts, and the mark and its animations drawn from the 64-unit brand geometry
    Fonts/                  Geist and Geist Mono (SIL OFL); a binary installed without them uses system fonts
  plugview/               The executable: AppKit shell that wires the modules together
    main.swift              Parses the command and dispatches it
    App/                    App delegate (hot-plug, permissions, commands) and menu
    Window/                 The player window and key handling
    Resources/Info.plist    Embedded in the binary; holds the camera/microphone prompt texts
Tests/PlugviewCoreTests/  Swift Testing suites for PlugviewCore
  Spec/                     Runs the shared fixtures in spec/fixtures
Tests/PlugviewUITests/    Brand, localization, accessibility and launcher snapshot tests
Tests/PlugviewCaptureTests/ The replay buffer with the real encoder on synthetic frames
spec/                     Behavior every platform must match: rules (README.md), JSON test fixtures, known field
                          issues and the hardware test plan
windows/                  Windows app (C#): core, capture/display/audio layer, plugview.exe (see windows/README.md)
linux/                    Linux app (Rust): core and the GTK/GStreamer app (see linux/README.md)
ios/                      iPad app (SwiftUI, Xcode project) on the shared modules (see ios/README.md)
docs/                     Performance notes and measurements, diagnostics after a crash, accessibility checks
```

**Rule of thumb:** a decision that can be tested without a capture card belongs in `PlugviewCore`. The
`PlugviewCapture` and `plugview` targets turn framework objects into `PlugviewCore` values, ask it what to do, and do it.

**Shared behavior lives in [`spec/`](spec/README.md).** The Windows and Linux apps are separate native ports that
must decide exactly like the Mac. To change a rule (device choice, modes, launcher states, options, the update
check), change its fixture in `spec/fixtures/` first, then the Swift code; `make check` fails until both agree.

## Code rules

- **Swift 6 language mode** with complete concurrency checking, plus `ExistentialAny`. Warnings fail CI.
- **`swift format --strict`** with the rules in `.swift-format`: no force unwraps, no `try!`, no implicitly
  unwrapped optionals, documentation comments that start with a one-line summary.
- **No third-party dependencies.**
- **Typed errors** that tell the user what to do next. Never crash on missing hardware.
- **Performance claims need numbers.** If a change is about latency, include `plugview --measure` output
  from before and after, and update [docs/PERFORMANCE.md](docs/PERFORMANCE.md).
- New tuning values go in `Constants.swift`, with a comment on how they were measured.

## Pull requests

1. Branch from `main`.
2. Run `make check`.
3. Add a line under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md) for anything a user would notice.
4. Describe how you tested it, and with which capture card if it touches capture.

## Releasing (maintainers)

1. Move the `Unreleased` entries in `CHANGELOG.md` under a new `## [x.y.z] - YYYY-MM-DD` heading and update the
   compare links at the bottom.
2. Set the version in `Sources/PlugviewCore/Constants.swift` and `Sources/plugview/Resources/Info.plist`
   (a test fails if they differ).
3. Commit and push `main`.
4. Run `scripts/release.sh` (a dry run: it builds, verifies, and stages the release in `.build/publish/x.y.z/`),
   then `scripts/release.sh --publish`.
5. Redeploy plugview-site (`./deploy.sh`) so its download links point at the new version.

Releases are hosted on plugview.app, not on GitHub. `--publish` uploads the versioned files to
`https://plugview.app/releases/x.y.z/` (never overwritten), copies them to `releases/latest/` under version-free
names, then points `releases/latest.json` at them, and finally tags `vx.y.z`. The app's update check reads
`latest.json`; its schema is `ReleaseFeed` in `Sources/PlugviewCore/Settings/ReleaseFeed.swift`. Each release
lists its downloads by platform, arch, and kind (`app` or `cli`), so builds for other platforms join the same
release as more entries. It needs the `plugview` AWS profile.
