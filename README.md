<p align="center"><img src="docs/images/icon.png" width="96" alt="Foldbar app icon"></p>
<h1 align="center">Foldbar</h1>
<p align="center">Hide a group of menu bar icons, check your Mac’s performance and turn trackpad gestures into shortcuts.</p>
<p align="center">
  <a href="https://github.com/CassioRoos/Foldbar/releases/latest"><strong>Download for Mac</strong></a> ·
  <a href="docs/TOUR.md"><strong>Take the screenshot tour</strong></a> ·
  <a href="docs/GUIDE.md">User guide</a> ·
  <a href="CONTRIBUTING.md">Start coding</a>
</p>

**Apple silicon · macOS 26 · Swift 6 · MIT**<br>
Free to use, modify and share. No account, subscription or license key.

![Foldbar Trackpad Map with eight example buttons, five symbols and a finger on the brightness strip](docs/images/trackpad.png)

*Example layout in Practice. Top 1 starts with area screenshots. You choose the other seven buttons and all symbol actions.*

## What can I do with it?

| I want to… | Try this |
| --- | --- |
| Clear space beside the clock | Hold **⌘** and drag movable icons to the left of Foldbar’s divider. Click the arrow to fold or reveal them. |
| See what’s using resources | Click the numbers beside the arrow for 12 readings. Pin up to four, pick colors and set sustained alerts. |
| Launch an app with a drawing | Assign a circle to Notes or choose your own app. Save a different layout for each app you work in. |
| Adjust volume or brightness | Hold **right ⌘** and slide along an edge. Both sides can also scroll a page, reverse direction or turn off. |
| Keep a Mac awake for a download | Start a timer, let the display sleep if you like, and get a reminder with an option to add 15 minutes. |
| Know when a build finishes | Connect a Terminal command or Apple Shortcut. An orange or red dot points to the result in Activity. |

[![System Stats with CPU and memory pinned, a bar preview, and options for charts and refresh speed](docs/images/stats.png)](docs/TOUR.md)

## Install Foldbar

1. Download [Foldbar 2.9 for Apple silicon](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar-2.9-macOS-arm64.zip) and double-click the ZIP.
2. Move **Foldbar.app** to **Applications** and open it. Look beside the clock. Foldbar runs in the menu bar without a Dock icon.
3. Select **Practice** in the sidebar before experimenting. The first launch defaults to **Live**. Change **At launch** separately to keep practicing after a restart.
4. Right-click the arrow for settings. Under **Menu Bar**, enable **Open at login** if you want it to start automatically.

The downloadable app is signed locally with an ad hoc signature. It has no Apple Developer ID signature or notarization. macOS may block it. Read [Apple’s safety guidance](https://support.apple.com/en-us/102445) or build the app from source below. The [release page](https://github.com/CassioRoos/Foldbar/releases/tag/v2.9.0) includes a SHA-256 checksum for checking the download.

## Try a gesture in under a minute

1. In **Practice**, press **Control–Option–G**. Click **Select area** on the on-screen pad. The footer shows what would happen.
2. Close the pad. In **Trackpad Map**, select **Live**, then **Top 1 → Try**.
3. Drag a rectangle to capture part of the screen. Press **Esc** to cancel instead.

For a physical gesture, hold **right ⌘** with your fingers off the trackpad. Wait for the cue, touch just to the right of the left strip along the top row, and release the key. The corners belong to the side strips. [See the map and gesture examples](docs/TOUR.md).

## Build from source

Use an Apple silicon Mac with Swift 6.2 and the macOS 26 SDK. Install Apple’s command line tools with `xcode-select --install` if needed. No package manager or third-party dependencies are required.

```sh
git clone https://github.com/CassioRoos/Foldbar.git
cd Foldbar
./build.sh
open build/Foldbar.app
```

Quit any other copy first. Run `./test.sh` for the parallel test suite. It samples live system readings and briefly starts and stops Keep Awake sessions.

- **New to Swift?** Follow [your first code change](CONTRIBUTING.md) from editing one label to checking the result.
- **Working with an AI assistant?** Start with [AGENTS.md](AGENTS.md) for code paths, constraints and verification steps. [llms.txt](llms.txt) indexes the docs.

## Privacy and compatibility

Foldbar stores preferences on your Mac. It has no analytics or server. Raw touches and chart history stay in memory. The Activity list clears on quit and only receives events from connected sources. Opening a website or launching another app uses that destination’s own privacy settings.

Physical zones depend on an undocumented built-in trackpad interface. Brightness and media control also use undocumented interfaces and can change with macOS updates. The on-screen Gesture Pad works with a mouse. **Page scroll** needs Accessibility access to scroll other apps. Leave that option off if you prefer. Check **Setup Check** for conflicts and [the troubleshooting guide](docs/GUIDE.md#review-and-troubleshooting) for fixes.

## License

[MIT](LICENSE) © 2026 CassioRoos. Keep the copyright and permission notice when sharing copies or substantial portions of the software.
