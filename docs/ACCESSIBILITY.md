# Accessibility

What the Mac and iPad apps do for VoiceOver, keyboard-only use, Reduce Motion, larger text and contrast, how each
point was checked (Phase 5.2, 2026-12-05), and what still needs a person with VoiceOver on real devices.

## What the apps do

| Area | Mac | iPad |
| --- | --- | --- |
| Labels | Every control in the controls bar, launcher, mode picker, menu bar panel and settings has a label; the mode chip and device menu say the current choice as their value; switches carry their own name and the detail as a hint | Same shared views |
| Decorative art | The mark, waiting and signal animations, status dots, chevrons and checkmarks are hidden | Same |
| Headers | Launcher titles, settings and menu bar sections, the resolution panel, signal notices, replay | Same |
| Announcements | Toasts and signal notices are announced when they appear | Same |
| Controls bar | Stays up while VoiceOver is on (also when it is turned on mid-play) and while keyboard focus is in it; Tab from the video brings it up | Stays up while VoiceOver is on |
| Toasts with an action | Stay 20 s instead of 6 s while VoiceOver is on | Same |
| Keyboard | Controls menu lists M (mute), up and down arrows (volume), S (screenshot), R (resolution), Cmd-R (record), Cmd-B (replay), and View has Cmd-L (clips) and Shift-Cmd-M (mini player); F and Escape for full screen as before; Escape closes the resolution popover, the menu bar panel, the signal notices, replay and settings; settings and replay windows are named | M, S, F, R, arrows, Cmd-comma as before; Escape closes the resolution panel and the settings sheet |
| Reduce Motion | Launcher screens crossfade without the zoom; controls fade without rising; brand animations show a still frame; the REC light stops blinking | Same, and the bar does not slide |
| Text size | Fixed (macOS has no Dynamic Type) | Settings sheet and signal notices follow Dynamic Type; notices scroll when taller than the screen |
| Contrast | Muted text #8C887F is 5:1 or better on every brand surface; with Increase Contrast it becomes #B8B3A8 (8.4:1 or better) | Same |

## How it was checked

- `make check`; `AccessibilityTests` checks the muted text contrast on every surface and that every literal
  `localized("…")` key in the apps has a Spanish entry.
- Mac app, run in app mode: the AX tree of the plugview process (walking `kAXChildren`) for the launcher, the
  menu bar panel (headings, named switches with hints) and the settings window; keys sent to the process only
  (`CGEvent.postToPid`): M prints `Muted` and up arrow `Volume 100%` through the new menu, as in v0.1; Tab with
  Keyboard navigation on puts the system focus ring on "Help me connect"; Escape closes the menu bar panel and the
  settings window. Fixed on the way: the settings window opened as a 323 x 80 strip that hid Done.
- iPad simulator demo states (`-demo settings`, `noSignal`, `blackPicture`, `picker`) at
  `accessibility-extra-large` text and with Increase Contrast.

## Needs a person on real devices

1. Mac with VoiceOver and a capture card: play, check the controls bar stays up, walk it with VO-arrows, adjust the
   volume with VO-Shift-arrows, open the resolution popover with R and pick a mode; hear the "card found" toast
   and a signal notice (unplug the HDMI cable).
2. Mac with Keyboard navigation on: Tab through the launcher device rows and Play, then from the video into the
   controls bar; Space activates; focus never disappears with the bar.
3. Mac with Reduce Motion and Increase Contrast on (not set in automation, they are global settings).
4. iPad with VoiceOver: the picture's "Fill screen" action, the scrub gesture closing the resolution panel,
   toasts and notices announced, the REC badge read as "Recording time".
5. iPad with a hardware keyboard and Full Keyboard Access: Tab through the settings sheet, Escape closes it.
6. Both apps in Spanish with VoiceOver.

Not covered: the launcher does not follow Dynamic Type (fixed-width layout); the controls bar text is fixed.
