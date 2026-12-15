<p align="center"><img src="Resources/AppIcon.svg" width="84" alt=""></p>
<h1 align="center">AnotherPomoApp</h1>
<p align="center">A native Pomodoro timer for the macOS menu bar.</p>
<p align="center"><strong><a href="https://github.com/perylene/AnotherPomoApp/releases/download/v1.0.0/AnotherPomoApp-1.0-arm64.dmg">Download for Apple silicon</a></strong> · <a href="#install-from-a-dmg">Installation</a> · <a href="https://github.com/perylene/AnotherPomoApp/releases/tag/v1.0.0">Release notes</a></p>

Choose a focus interval and a break, then close the window and follow the countdown in your menu bar. Your session history stays on your Mac.

<p align="center">
  <img src="Screenshots/Settings.png" width="40%" alt="Settings for timer durations and automatic switching">
  <img src="Screenshots/Statistics.png" width="48%" alt="Statistics and CSV export with sample sessions">
</p>

## Features

- Start a Focus or Break session from the main window, including with Command-1 and Command-2.
- Turn on **Auto-switch modes** to select the next mode when a timer finishes. Leave it off to keep the current mode selected.
- With auto-switching on, choose Manual (default) to start each timer yourself or Automatic to repeat until you press Stop. After sleep, an expired timer starts just one fresh session.
- Optional long breaks replace the regular break after every four completed focus sessions by default. Enable Long breaks in Settings to adjust the interval (1–12 sessions) and duration (default 15 minutes). Command-2 starts the displayed break.
- Cycle progress survives relaunches. Changing the interval, toggling long breaks or clearing all statistics resets the count.
- Press Space to start or stop in the main window. Click Auto-close to change the setting immediately.
- Use the speaker button in Settings to preview the completion sound even when sound is off.
- Enable Launch at login in Settings and click Save to register the app with macOS. This is off by default.
- See the countdown in the menu bar. If no new timer starts, Done stays visible until you open the window.
- Adjust the durations of Focus and Break and optionally play a sound on completion.
- Keep the app running in the menu bar when the window closes.
- Review the last 10 sessions and all-time totals. Choose **Statistics → Export CSV** to save the full history.

## Requirements

macOS 14 or later. Liquid Glass controls are used on macOS 26 and later. Older versions use standard controls. Building from source requires Xcode with Swift 6 and the macOS 26 SDK or later.

## Install from a DMG

The 1.0 DMG targets Apple silicon (arm64) and macOS 14 or later. It ships without Developer ID signing or Apple notarization. macOS may block the first launch.

1. Download the DMG for your Mac from [GitHub Releases](https://github.com/perylene/AnotherPomoApp/releases). Check its SHA-256 against the published checksum.
2. Open the DMG, drag AnotherPomoApp to Applications, eject the disk image and open the app from Applications.
3. If macOS cannot verify the developer and you trust the download, go to **System Settings → Privacy & Security**. Look for AnotherPomoApp, click **Open Anyway** if available and confirm.

If the checksum differs or macOS reports malware or damage, stop and do not open the app. See [Apple’s guidance on opening apps safely](https://support.apple.com/en-us/102445).

## Run from source

Open `Package.swift` in Xcode, select the `AnotherPomoApp` scheme, and press Command-R. Alternatively, run:

```sh
swift run
```

To build a local macOS application bundle:

```sh
sh Scripts/make-app.sh
open build/AnotherPomoApp.app
```

The script builds for the current Mac and applies a local ad hoc signature. This requires no developer certificate and does not verify the publisher’s identity.

Run `swift test` to check the project. Run `sh Scripts/make-dmg.sh` to create a disk image and SHA-256 checksum in `build/`.

## Data and privacy

**Your data belongs to you.** Every session is stored locally on your Mac. Export your full saved history as CSV anytime. No accounts, tracking or cloud sync.

The SQLite database lives at `~/Library/Application Support/AnotherPomoApp/history.sqlite`. Hover over or click the info icon in Statistics to see the location. Preferences and cycle progress use macOS UserDefaults.

To open the hidden folder in Finder, press Shift-Command-G and paste `~/Library/Application Support/AnotherPomoApp/`. Keep the SQLite companion files together. Use Export CSV for a portable copy of your session history.


### CSV export

Choose **Statistics → Export CSV** and select a destination. The UTF-8 file contains a header followed by one row per saved session, oldest first. There is no ten-row limit on exports.

| Columns | Meaning |
| --- | --- |
| Date, Start, End, UTC Offset | Local start date and time, end date and time, and the UTC offset at the start. End is calculated from elapsed seconds using the same offset. |
| Mode, Break Type | Focus or Break. Breaks are marked Short or Long. |
| Planned Seconds, Actual Seconds | Scheduled duration and elapsed time in whole seconds. |
| Status | Completed, Stopped, Quit, Running or Interrupted. |
| Start Type | Manual (including keyboard shortcuts) or Automatic. |

Running sessions include the elapsed time so far and a blank end time. After an unexpected exit, the next launch marks an unfinished session as Interrupted and leaves the unknown duration and end time blank.

**Clear recent sessions** deletes up to 10 entries from history and future exports. Older entries become visible. All-time totals and the last start stay intact. **Clear all statistics** removes saved history and resets totals and cycle progress. An active session continues and counts as one start. Neither action deletes CSV files you have already saved.

## Repository layout

- `Sources/AnotherPomoApp/`: SwiftUI interface and timer logic.
- `Tests/AnotherPomoAppTests/`: isolated tests for timing, sound, presets, history and statistics. Run with `swift test`.
- `Package.swift`: Swift package manifest.
- `Resources/Info.plist` and `Resources/AppIconV7.icns`: app bundle metadata and app icon. The idle menu bar icon uses the system timer symbol.
- `Resources/AppIcon.svg`: editable icon source.
- `Scripts/make-app.sh`: local app bundle builder.
- `Scripts/make-dmg.sh`: disk image and checksum builder.
- `Scripts/make-icon.swift`: icon image generator used with a rendered PNG of the SVG.
- `CHANGELOG.md` and `LICENSE`: project history and license.

Generated files in `.build/`, `.swiftpm/`, `build/`, and `Resources/*.iconset/` are excluded from Git.

## License

MIT. See [LICENSE](LICENSE).
