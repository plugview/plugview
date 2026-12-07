# plugview for Linux

A preview: the same app as on the Mac, on GTK 4 and GStreamer.

| Crate | What it is |
| --- | --- |
| `crates/plugview-core` | The shared decisions, tested against `spec/fixtures` |
| `crates/plugview` | The app and the command: device classification from sysfs, GStreamer pipelines into a GTK 4 window (graphics offload), card audio, the launcher, controls, signal watch and tray |

## Install the preview

As a Flatpak (any distribution with Flatpak and Flathub, the Steam Deck included), from
`plugview-linux-x86_64.flatpak` on plugview.app:

```sh
flatpak install --user plugview-linux-x86_64.flatpak
flatpak run app.plugview.plugview --list   # the command; the app is in the app grid
```

Or from `plugview-linux-x86_64.tar.gz`:

```sh
tar xzf plugview-linux-x86_64.tar.gz && cd plugview-*/ && ./install.sh
```

It puts `plugview` in `~/.local/bin` and the app in the app grid; `./install.sh --uninstall` removes both.

- **From the app grid** (`plugview --app`): one window, choices remembered, and a tray icon on KDE, the Steam Deck's
  desktop, and GNOME with the AppIndicator extension. Closing the window releases the card and keeps plugview in
  the tray, where it can open by itself when a card is plugged in and start at login. Without a tray, closing quits.
- **Updates:** direct-download app launches check plugview.app at most once a day, in the background. The Updates
  menu beside the window buttons and the tray offer “Update to 0.5.0…” when a newer Linux download exists; it opens
  with the system handler and never installs anything. “Check for updates” is on by default and can be turned off
  in either menu. Attempts, including failures, are remembered; failures show no notice. The tarball requests `app`,
  the sandboxed bundle requests `flatpak`. The command never checks.
- **From a terminal** (`plugview`): the command, with the Mac's options and messages; closing the window quits.

## Build it

Needs GTK 4.16+, libadwaita 1.6+, Pango 1.56+ and GStreamer 1.24+ with their development files, and Rust 1.92+
(Fedora 42, Ubuntu 25.04, Debian 13, Arch or newer):

```sh
# Fedora
sudo dnf install gcc gtk4-devel libadwaita-devel gstreamer1-devel gstreamer1-plugins-base-devel gstreamer1-plugins-good gstreamer1-plugins-bad-free
# Ubuntu 25.04 or later, Debian 13 or later
sudo apt install build-essential libgtk-4-dev libadwaita-1-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev gstreamer1.0-plugins-good gstreamer1.0-plugins-bad
# macOS (development only: AVFoundation stands in for V4L2)
brew install gtk4 libadwaita gstreamer
```

The update request reuses GStreamer's `souphttpsrc` (libsoup, from the Good plugins) and `appsink` (Base plugins),
with a 10-second deadline and a 256 KiB feed limit; no additional Rust HTTP crate is needed. Missing plugins simply
skip the check. GIO's URI file backend would require GVfs HTTP support, which is not guaranteed in the sandbox.
The direct-download Flatpak has network access for this check. It is not published on Flathub. Future store or
Flathub packages must build with `PLUGVIEW_DISTRIBUTION=store` or `PLUGVIEW_DISTRIBUTION=flathub` to disable the
feed and its UI regardless of saved settings; an installed app origin of `flathub` or `flathub-beta` also disables it.

## Checks

```sh
cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo test
```

Window checks without a Linux PC (native arm64 Fedora 42 under Xvfb; results land in `target/ui-check/`):

```sh
docker run --rm --platform linux/arm64 -v "$PWD/..":/src -v "$PWD/target/ui-check":/out fedora:42 bash /src/linux/scripts/keys.sh
docker run --rm --platform linux/arm64 -v "$PWD/..":/src -v "$PWD/target/ui-check":/out fedora:42 bash /src/linux/scripts/tray.sh
```

The Flatpak (`flatpak/app.plugview.plugview.yml`; `scripts/flatpak.sh` builds it, `scripts/flatpak-check.sh` runs it
against the kernel's virtual capture device, `vivid`) has two sandbox details: it reads `/run/udev` because GStreamer
lists V4L2 devices through udev, and it watches `/dev` for cards being plugged in because udev's events do not reach
the sandbox.

`keys.sh` checks the volume, mute and zoom keys (`keys.log`, `geometry.txt`); `tray.sh` runs a stub tray host
(`watcher.py`) and checks the menu, closing to the tray, a second launch, launch at login, Quit, and quitting
without a tray (`tray.log`).

## Run it

```sh
cargo run --release -- --list
cargo run --release -- --measure
cargo run --release
```

The window speaks English or Spanish, following `LANGUAGE`, `LC_ALL`, `LC_MESSAGES` and `LANG` as gettext does
(`LANG=es_MX.UTF-8 cargo run --release`); the command's output stays English. The text is a compiled-in table in
`crates/plugview/src/strings.rs`, worded as the Mac's `es.lproj/Localizable.strings`; a test fails when a string the
window shows has no Spanish or a translation loses a `{}` placeholder.

Keys in the window: `F` or `F11` full screen, `Esc` leaves it, `M` mutes, `↑` `↓` volume, `S` screenshot,
`Ctrl+0` actual size, `Ctrl+=` `Ctrl+-` zoom, `Ctrl+W` closes the window, `Q` or `Ctrl+Q` quits. Add `--app` to run it as the
app (tray, remembered choices).

What to check first on a Linux PC (phase 6.7; L1 and L2 in `spec/hardware-test-plan.md`):

1. `--list` shows the card once, marked `[usb]`, and its audio input with the same `id`-matching USB parent.
2. `--measure` reports the full frame rate, `Path zero-copy (dmabuf to GTK)` on Wayland, and for an MJPEG card
   the decoder (`vajpegdec` with VA-API, else `jpegdec`).
3. The window plays with sound; `GDK_DEBUG=offload cargo run --release` shows the video offloaded on GNOME Wayland.
4. Glass to glass against OBS and `mpv av://v4l2:/dev/video0 --profile=low-latency --untimed`.
