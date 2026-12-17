<p align="center"><img src="Screenshots/AppIcon.png" width="84" alt=""></p>
<h1 align="center">AnotherPomoApp</h1>
<p align="center">A native Pomodoro timer for the macOS menu bar.</p>
<p align="center">
  <strong><a href="https://github.com/perylene/AnotherPomoApp/releases/download/v1.1.0/AnotherPomoApp-1.1-arm64.dmg">Download for Apple silicon</a></strong> · <a href="#install-from-a-dmg">Installation</a> · <a href="https://github.com/perylene/AnotherPomoApp/releases/tag/v1.1.0">Release notes</a>
</p>

<p align="center">
  <img src="Screenshots/APA-ui.png" width="552" alt="AnotherPomoApp with a 25-minute Focus session ready to start">
</p>

<details>
<summary>More screenshots</summary>

<p align="center">
  <img src="Screenshots/Settings.png" width="40%" alt="Settings for timer durations and automatic switching">
  <img src="Screenshots/Statistics.png" width="48%" alt="Statistics with recent sessions and all-time totals">
</p>

</details>

## Using the timer

Start with 25 minutes of focus and a 5-minute break, or set your own durations in Settings. The window hides by default when you start a timer. Hover over the menu bar countdown to see when the timer ends, or click it to reopen the window.

- In Settings, use **When a timer ends** to keep the current mode, select the next mode and wait (the default), or start the next timer automatically.
- Enable **Long breaks** to set how often you take a longer break and how long it lasts.
- Turn on a completion sound or launch at login in Settings.

| Shortcut | Action in the main window |
| --- | --- |
| Space | Start or stop the timer |
| ⌘1 | Start Focus |
| ⌘2 | Start Break or Long Break when due |
| ⌘, | Open Settings |

## Install from a DMG

The download requires a Mac with Apple silicon and macOS 14 or later. This build has no Developer ID signature or Apple notarization.

1. Download the DMG and [SHA256SUMS.txt](https://github.com/perylene/AnotherPomoApp/releases/download/v1.1.0/SHA256SUMS.txt) to the same folder. Run `shasum -a 256 -c SHA256SUMS.txt` there and check that the result is `OK`.
2. Open the DMG, drag AnotherPomoApp to Applications, then launch it from there.
3. If macOS cannot verify the developer and you trust the download, follow [Apple’s instructions for opening the app](https://support.apple.com/en-us/102445).

To update from 1.0, quit the app with ⌘Q and replace it in Applications. Your settings and session history carry over.

## Data and privacy

Session history stays on your Mac in `~/Library/Application Support/AnotherPomoApp/history.sqlite`. There are no accounts, analytics or cloud sync.

**Statistics** shows all-time totals and the 10 most recent sessions grouped by day. Choose **Export CSV** to save every stored session, one per row. To locate the database, choose **••• → Show in Finder**.

<details>
<summary>CSV fields and history controls</summary>

Each row includes the date, start and end times, UTC offset, mode, break type, planned and actual seconds, status and start type (manual or automatic). Running sessions have no end time. Interrupted sessions have no end time or actual duration.

**Clear Recent Sessions** removes up to 10 entries from history and future exports while keeping all-time totals. **Clear All Statistics** resets history, totals and cycle progress. A running timer continues.

</details>

## Build from source

Use Xcode with Swift 6 and the macOS 26 SDK or later. Run these commands from the project directory.

```sh
swift test
sh Scripts/make-app.sh
open build/AnotherPomoApp.app
```

To create a disk image and checksum in `build/`, run `sh Scripts/make-dmg.sh`.

## License

[MIT](LICENSE).
