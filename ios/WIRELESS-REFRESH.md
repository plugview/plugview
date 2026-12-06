# Keep the iPad build installed without a cable (free personal team)

A free personal team signs the iPad app for 7 days. When the iPad is far from the Mac, a small
always-on Linux computer on the iPad's network (a Raspberry Pi works) can install each new build
over Wi-Fi and open it. The Mac re-signs; the Linux host only installs and launches.

```text
Mac (Xcode signing) --ssh over a VPN such as Tailscale--> Linux host --Wi-Fi--> iPad
```

Tested on 2026-11-18: iPad Pro 12.9-inch (3rd generation), iPadOS 26.7.1, Xcode 27.2,
`pymobiledevice3` 11.59.0 on Debian 13 (arm64). The Mac was routed through another network to
prove it does not need to see the iPad.

## Security first

A pair record grants broad access to the iPad (apps, files, backups). Keep it readable only by a
dedicated account on the Linux host, get the iPad owner's consent, and give the Mac a key that can
run only the install, launch and check commands (`restrict,command="..."` in `authorized_keys`).
Settings › General › Transfer or Reset iPad › Reset › Reset Location & Privacy revokes every pairing.

## One-time setup (iPad on a cable to the Linux host once)

The iPad already runs a build from Xcode (Developer Mode on, developer certificate trusted).

1. On the Linux host: install `usbmuxd` from the distribution, create a system account (for example
   `plugview-bridge`, home mode 0700) and a Python venv with a pinned `pymobiledevice3`.
2. Connect the iPad by USB, unlock it and tap Trust. `usbmuxd` stores its own pair record in
   `/var/lib/lockdown`; `pymobiledevice3 lockdown pair` may then report that usbmuxd refused to save a
   second one, which is harmless.
3. Allow Wi-Fi connections for that pairing and keep a private copy of the record for the account:

   ```sh
   pymobiledevice3 lockdown wifi-connections --udid UDID on
   pymobiledevice3 lockdown save-pair-record --udid UDID ~/.local/share/pymobiledevice3/UDID.plist
   chmod 600 ~/.local/share/pymobiledevice3/*.plist
   ```

4. Unplug the cable. Create the developer-tunnel pairing over Wi-Fi (no prompt; it rides the trusted
   lockdown connection):

   ```sh
   pymobiledevice3 lockdown remotepairing --pair --mobdev2 --udid UDID
   ```

## Each refresh

On the Mac:

1. Delete the cached `iOS Team Provisioning Profile: <bundle id>` from
   `~/Library/Developer/Xcode/UserData/Provisioning Profiles` so Xcode issues a new 7-day profile.
2. Delete `Build/Products` in the derived-data folder, then build:

   ```sh
   xcodebuild -project ios/plugview.xcodeproj -scheme plugview-ipad -configuration Debug \
     -destination 'generic/platform=iOS' -derivedDataPath "$DERIVED" -allowProvisioningUpdates \
     DEVELOPMENT_TEAM=TEAMID PRODUCT_BUNDLE_IDENTIFIER=your.bundle.id CODE_SIGN_STYLE=Automatic build
   ```

   An incremental build replaces `embedded.mobileprovision` without re-signing the app, so the
   installed app would be rejected. Always rebuild the products and check before sending:
   `codesign --verify --strict plugview.app`, and the profile's `ExpirationDate` is about 7 days away.
3. Package `Payload/plugview.app` as a zip (`.ipa`) and send it to the Linux host.

On the Linux host, as the dedicated account:

```sh
pymobiledevice3 apps install --mobdev2 --udid UDID plugview.ipa
pymobiledevice3 developer dvt launch --remotepairing --udid UDID --kill-existing your.bundle.id
```

The device registered once in the free team keeps receiving new profiles without being connected
to the Mac. Schedule the refresh every 4 days so a missed run leaves 3 days to retry.

## Known behavior

- Bonjour discovery over Wi-Fi is intermittent: retry a few times about 10 to 30 seconds apart.
- `lockdown info` over Wi-Fi reports `TrustedHostAttached: false`; that field describes USB.
- Launching needs the developer disk image that Xcode mounted. After the iPad restarts it is
  unmounted: installs keep working; mount it again with `pymobiledevice3 mounter auto-mount
  --remotepairing --udid UDID` before launching.
- The iPad must be on the same Wi-Fi as the Linux host. If refreshes stop for more than 7 days the
  app does not open until the next install; its data is kept.
- The paid Apple Developer Program (phase 3.1) issues one-year profiles and TestFlight, which makes
  this unnecessary.
