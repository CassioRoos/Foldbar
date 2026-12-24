<p align="center"><img src="docs/images/icon.png" width="96" alt="Foldbar app icon"></p>
<h1 align="center">Foldbar</h1>
<p align="center"><strong>Fold away the menu bar icons you rarely use.<br>One arrow brings them back and tells you when something needs attention.</strong></p>

<p align="center"><img src="docs/images/folding.gif" width="780" alt="Simplified animation. Seven app icons crowd the menu bar. A click on the arrow folds them away. An orange dot appears on the arrow when a build finishes. Another click brings the icons back."></p>

<p align="center"><a href="https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg"><img src="docs/images/download.svg" width="248" height="52" alt="Download Foldbar for Mac"></a></p>

<p align="center">Free and open source · No account · No analytics · No permissions needed to fold icons<br>
For Apple silicon Macs on <strong>macOS 26</strong>. <a href="#does-it-work-on-macos-27">macOS 27 isn’t supported yet</a>.</p>

<p align="center">
  <a href="#install-foldbar">Install</a> ·
  <a href="#fold-your-first-icon">Fold your first icon</a> ·
  <a href="docs/TOUR.md">Picture tour</a> ·
  <a href="docs/GUIDE.md">User guide</a> ·
  <a href="#build-from-source">Build it yourself</a>
</p>

You know that one app you open once a month, but somehow its icon gets a permanent spot next to the clock?

I had a few of those. I wanted to keep the apps running and tuck their icons away until I needed them. That’s how Foldbar started.

## Fold your first icon

1. Hold the **left ⌘** key and drag an icon to the **left of Foldbar’s divider**, the thin line beside the arrow. If you can’t see the line, right-click the arrow and choose **Show icons**.
2. Click the arrow. The icon folds away and its app keeps running.
3. Click again and it’s right there. **Control–Option–B** does the same from the keyboard.

Hover over the arrow for a quick peek, or let the icons hide by themselves after a few seconds. If that’s all you came for, you’re set.

## There’s more behind the arrow

Everything here is optional. Click a picture for the steps.

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/TOUR.md#4-draw-a-shortcut"><img src="docs/images/trackpad-card.png" alt="Trackpad Map with four buttons along the top and bottom, five symbols in the center and a finger marker on the brightness strip"></a>
      <h3>Draw a circle to open Notes</h3>
      <p>Hold right ⌘ and draw on your trackpad to open apps or take a screenshot. Slide along the edges for volume and brightness. New installs start in Practice, where nothing runs until you’re ready.</p>
    </td>
    <td width="50%" valign="top">
      <a href="docs/TOUR.md#5-see-what-your-mac-is-doing"><img src="docs/images/stats-card.png" alt="System Stats with CPU and memory pinned among twelve live readings"></a>
      <h3>See why your Mac feels slow</h3>
      <p>Pin up to four of 12 live readings, such as CPU, memory pressure or download speed. Pick your own colors and limits, and get a dot when storage runs low.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="docs/TOUR.md#7-keep-a-download-running"><img src="docs/images/keep-awake-card.png" alt="Keep Awake ready to start, with session lengths from one minute to five hours, until stopped, or a custom time"></a>
      <h3>Let the download finish</h3>
      <p>Keep your Mac awake for 30 minutes, five hours or until you stop it. A reminder before the end lets you add 15 minutes without starting over.</p>
    </td>
    <td width="50%" valign="top">
      <a href="docs/TOUR.md#8-read-the-dot"><img src="docs/images/activity-card.png" alt="Activity listing a finished Terminal job, a finished shortcut and a Keep Awake reminder"></a>
      <h3>Know when your build is done</h3>
      <p>Put one command in front of a Terminal job and a dot appears on the arrow when it finishes. The dot is orange when it worked and red when it failed.</p>
    </td>
  </tr>
</table>

## Install Foldbar

1. [**Download Foldbar.dmg**](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg) and double-click it.
2. Drag **Foldbar** onto the **Applications** folder in the window.
3. Open **Foldbar** from Applications and look for the little arrow near the clock. There’s no Dock icon.

**macOS will normally block the first launch.** Foldbar isn’t notarized by Apple yet, so your Mac can’t check who made it. If you’re happy to go ahead:

1. Open Foldbar once and close the warning.
2. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the message about Foldbar.
3. Confirm with **Open**. macOS may ask for your password.

Apple explains this in [Safely open apps on your Mac](https://support.apple.com/en-us/102445). You may need to do it again after an update. If you’d rather not, you can [build from source](#build-from-source).

> [!NOTE]
> **These pages describe 2.9.1**, which isn’t released yet. The 2.9 download looks a little different and starts gestures in **Live**. The [changelog](CHANGELOG.md) lists what changed.

<details>
<summary><strong>Prefer Terminal?</strong> Download and verify Foldbar 2.9 with curl</summary>

<br>

Paste this block into Terminal. It downloads the same disk image into a temporary folder and checks its SHA-256 checksum before opening it. Finish by dragging Foldbar to Applications as above. You’re never asked to run a downloaded script.

```sh
(
  set -e
  folder=$(mktemp -d)
  cd "$folder"
  curl -q -fSL --proto '=https' --proto-redir '=https' -o Foldbar.dmg \
    https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg
  echo '81939a050e8afb7a1b92d3a1ded3ed600601cb6065d176d7aa120b19e0e06df8  Foldbar.dmg' | shasum -a 256 -c -
  open Foldbar.dmg
)
```

If the checksum fails, discard the download. A matching checksum confirms the file matches this release. It doesn’t verify the developer’s identity.

</details>

<details>
<summary><strong>Already have Foldbar?</strong> Update it</summary>

<br>

Quit Foldbar from the arrow’s menu, then drag the new copy into Applications. If you have 2.9 from the ZIP, it’s the same app as the disk image.

The 2.9 download can’t check for updates. From 2.9.1 on, right-click the arrow and choose **Check for Updates…**, or turn on a daily check in **Updates…**. You decide when to [download and install a new version](docs/GUIDE.md#software-updates).

If **Page scroll** stops working after an update, remove Foldbar under **System Settings → Privacy & Security → Accessibility** and add it again. macOS may treat the updated copy as a different app.

</details>

[ZIP download](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar-2.9-macOS-arm64.zip) · [Checksums and release notes](https://github.com/CassioRoos/Foldbar/releases/tag/v2.9.0)

## Good questions

### Does it work on macOS 27?

Not yet. Folding relies on a very wide menu bar item that macOS 27 drops, and trackpad gestures only work on macOS 26. If you rely on Foldbar, please stay on macOS 26 for now.

### What does it send over the internet?

Only update checks, and only if you ask for one or turn on the daily check. They contact GitHub for the latest public release and send no settings, gesture data or system readings. Your preferences stay on your Mac. Raw touches and chart history stay in memory, and the Activity list clears on quit.

### Which permissions does it need?

None for folding, stats or Keep Awake. **Page scroll** needs Accessibility access to scroll other apps, so leave that option off if you prefer. The screenshot action may make macOS ask for Screen Recording permission.

### Does it read my Terminal or notifications?

No. A Terminal job or Apple Shortcut reports only after you [connect it to Foldbar](docs/GUIDE.md#terminal), and it sends only “finished” or “failed”, never the command or its output. Foldbar doesn’t read other apps’ notifications either. Any program running on your Mac that knows Foldbar’s event channel can add a “finished” or “failed” entry. It can’t add its own text.

### Could a macOS update break something?

Yes. Trackpad zones, brightness and media control use undocumented macOS interfaces, which can change. The on-screen Gesture Pad works with a mouse. If something stops working, open **Setup Check** or see [the troubleshooting guide](docs/GUIDE.md#review-and-troubleshooting).

## Build from source

Foldbar is written in Swift with no third-party dependencies. You need an Apple silicon Mac with Swift 6.2 and the macOS 26 SDK. If the command line tools are missing, run `xcode-select --install`.

```sh
git clone https://github.com/CassioRoos/Foldbar.git
cd Foldbar
./build.sh
open build/Foldbar.app
```

Quit any other copy first. Run `./test.sh` for the tests. They read live system sensors and briefly start and stop Keep Awake.

- **New to Swift?** [Your first code change](CONTRIBUTING.md) goes from editing one label to checking the result.
- **Looking for a feature?** The [code map](docs/ARCHITECTURE.md) links each one to its Swift files and tests.
- **Working with an AI assistant?** Start with [AGENTS.md](AGENTS.md). [llms.txt](llms.txt) indexes the docs.
- **Found a security problem?** Please [report it privately](SECURITY.md).

## License

[MIT](LICENSE) © 2026 CassioRoos. Keep the copyright and permission notice when sharing copies or substantial portions of the software.
