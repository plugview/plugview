# Diagnostics: evidence after a crash

plugview keeps its own evidence on the Mac it runs on. Nothing is sent anywhere: every file below stays on your
disk until you delete it or choose to share it.

## What the app records

| What | Where | When |
| --- | --- | --- |
| State changes: launch, quit, device connected or disconnected (video or audio), card starting, started (mode, audio), start failures, session runtime errors, "no signal" reopen attempts, the audio output used at each start | Unified log, subsystem `app.plugview.plugview` | Every run, app or command. Never one entry per frame. |
| Run marker: the last state change of the current run | `~/Library/Logs/plugview/running` | App launches only. Deleted on a normal quit. |
| "plugview closed unexpectedly after <time>" notice, with **Details** opening the folder above | Toast at the top of the window | Next app launch after a run that did not quit normally (crash, hang then force quit, power loss, `kill -9`). |
| MetricKit crash and hang reports | `~/Library/Logs/plugview/diagnostic-<time>-<id>.json` | Whenever macOS hands them over, usually on a later app launch. macOS may deliver none for ad-hoc signed builds; the crash reports below are then the source. |
| macOS crash reports | `~/Library/Logs/DiagnosticReports/plugview-*.ips` | Every crash, by macOS. Kept about 30 days. |

The command (`plugview` in a terminal) prints and exits exactly as before; it writes only to the unified log.

## After a crash, on either Mac

1. Note the time, and what you were doing (unplugged the card, the HDMI cable, switched the console off...).
2. Open plugview again. If it shows "plugview closed unexpectedly", the marker confirms the run did not quit.
3. Save the unified log for the last two hours (adjust `--last` to cover the crash):

   ```sh
   log show --last 2h --predicate 'subsystem == "app.plugview.plugview"' --style compact > ~/Desktop/plugview-log.txt
   ```

   For Core Audio and camera messages around the same moment, add the system side for the crash minute
   (replace the times):

   ```sh
   log show --start '2026-10-28 21:40:00' --end '2026-10-28 21:42:00' \
     --predicate 'process == "plugview" OR subsystem == "com.apple.cmio" OR subsystem == "com.apple.coreaudio"' \
     > ~/Desktop/plugview-system.txt
   ```

4. Copy the crash reports and plugview's own files:

   ```sh
   ls -lt ~/Library/Logs/DiagnosticReports/ | grep -i plugview
   cp ~/Library/Logs/DiagnosticReports/plugview-* ~/Library/Logs/plugview/* ~/Desktop/ 2>/dev/null
   ```

   Console.app shows the same reports under **Crash Reports** (search "plugview").
5. If the app froze instead of quitting, take a sample before force quitting it:
   `sample plugview 10 -file ~/Desktop/plugview-sample.txt`.

What the files say:

- **The last log line before the gap** is the last thing plugview did. "starting UGREEN 25773" with no "started"
  after it means it stopped while opening the card; "disconnected ..." then nothing means it stopped while the card
  was going away.
- **A `.ips` crash report** names the crashing thread. Frames in `CMIOBaseUnits`, `CoreAudio` or `AVFCapture` point
  at the card's teardown inside macOS; frames in `plugview` point at our code.
- **No `.ips`, but the marker notice** means plugview did not crash: it was force quit, killed, or the Mac lost power.

## Replug test (card at the desk)

Run it with the app opened from Finder, while a terminal follows the log:

```sh
log stream --predicate 'subsystem == "app.plugview.plugview"' --style compact
```

Each step waits for the picture (or the launcher) before the next one. After each step the app must still be open.

1. Plug the UGREEN 25773 into the Mac with the PS5 (or Switch) on. Picture and sound start by themselves.
2. Unplug the card's USB cable while it plays. The launcher shows "Waiting for signal". Plug it back in: picture and
   sound return.
3. Unplug the USB cable and plug it back within one second. Picture and sound return.
4. Unplug the USB cable right after plugging it in, before the picture appears (this is the start race fixed in this
   phase). The launcher shows "Waiting for signal"; plug in again and it plays.
5. Unplug the HDMI cable from the card while it plays. "No signal" shows and the log lists reopen attempts. Plug it
   back: the picture returns without touching the app.
6. Switch the console off and on (PS5: hold power for rest mode, then wake). The picture returns.
7. With the window closed (plugview in the menu bar), unplug and replug the card. The window opens again if
   "Open when a card is plugged in" is on.
8. Change the resolution from the controls bar, then unplug the USB cable during the restart.
9. Repeat steps 2 to 5 ten times in a row.
10. Quit plugview from the menu, open it again: no "closed unexpectedly" notice. If any step closed the app, collect
    the evidence above before anything else.
