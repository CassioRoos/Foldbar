<p align="center"><img src="docs/images/icon.png" width="80" alt="Foldbar app icon"></p>
<h1 align="center">Foldbar</h1>
<p align="center"><strong>Fold away the menu bar icons you rarely use. One arrow brings them back and tells you when something needs attention.</strong></p>

<p align="center"><img src="docs/images/folding.png" width="640" alt="Expanded, three blue app icons sit to the left of the divider. Folded, those icons disappear while the arrow, battery, Wi-Fi and clock stay in place."></p>

<p align="center">
  <a href="https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg"><strong>Download for Mac (.dmg)</strong></a> ·
  <a href="#install-foldbar">How to install</a> ·
  <a href="docs/TOUR.md">Take the screenshot tour</a> ·
  <a href="docs/GUIDE.md">User guide</a> ·
  <a href="CONTRIBUTING.md">Start coding</a> ·
  <a href="docs/ARCHITECTURE.md">Code map</a>
</p>
<p align="center">Apple silicon · macOS 26 · Free under MIT · No account or license key</p>

> [!IMPORTANT]
> **macOS 27 isn’t supported yet.** Folding relies on a very wide menu bar item that macOS 27 drops, and trackpad gestures only work on macOS 26. If you rely on Foldbar, please stay on macOS 26 for now.

You know that one app you open once a month, but somehow its icon gets a permanent spot next to the clock?

I had a few of those. I wanted to keep the apps running and tuck their icons away until I needed them. That’s how Foldbar started.

The same arrow can also show a small dot when a build finishes, a timer is about to end or your disk is filling up. [Live stats](#what-are-those-numbers) and [Keep Awake](#keep-a-download-running) are there if you want them. [Trackpad gestures](#what-if-you-could-draw-a-circle-to-open-notes) are opt-in and start in Practice.

## Let’s clean up your menu bar

Pick one icon you’d be happy to see a little less often. The first time you open Foldbar, Settings shows these same three steps on the **Menu Bar** page.

1. Find Foldbar’s arrow near the clock. If you can’t see the thin divider, right-click the arrow and choose **Show icons**.
2. Hold the **left ⌘** key and drag the icon to the **left of the divider**. Leave the arrow on the right, along with anything you want to keep visible. Use the left key because the right one is for trackpad gestures.
3. Click the arrow. Your icon folds away and the app keeps running. Click again and it’s right there.

Close settings and hover over the arrow when you just need a quick peek. Click the arrow during a peek and the icons stay open. If you’d rather use the keyboard, **Control–Option–B** does the same thing as clicking the arrow.

Right-click the arrow and go to **Foldbar Settings… → Menu Bar** to choose how long the icons stay visible, change the shortcut or turn on **Open at login**. [See the menu bar settings](docs/TOUR.md#1-fold-one-icon).

If that’s all you came for, you’re set. You can even turn off **System Stats → Show in menu bar** to leave just the arrow.

## Install Foldbar

On an Apple silicon Mac running macOS 26? [**Download Foldbar.dmg**](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg) and you’re three steps away.

1. Double-click **Foldbar.dmg** in Downloads.
2. Drag **Foldbar** onto the **Applications** folder in the window. Once it finishes copying, eject the Foldbar disk in Finder.
3. Open **Foldbar** from Applications. Look for the little arrow near the clock. You won’t see a Dock icon.

**macOS will normally block the first launch.** Foldbar isn’t notarized by Apple yet, so your Mac can’t check who made it. If you’re happy to go ahead:

1. Open Foldbar once and close the warning.
2. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the message about Foldbar.
3. Confirm with **Open**. macOS may ask for your password.

Apple explains this in [Safely open apps on your Mac](https://support.apple.com/en-us/102445). You may need to do it again after an update. If you’d rather not, you can [build from source](#build-from-source).

**Already have Foldbar 2.9 from the ZIP?** You’re all set. It’s the same app. For future updates, quit Foldbar from the arrow’s menu before replacing it.

**Using Page scroll?** It needs Accessibility permission, and macOS may treat an updated copy as a different app. If scrolling stops after an update, remove Foldbar under **System Settings → Privacy & Security → Accessibility** and add it again.

**These pages describe 2.9.1**, which isn’t released yet. The 2.9 download looks a little different and starts gestures in **Live**. The [changelog](CHANGELOG.md) lists what changed. Screenshots are from 2.9 too, so small details may differ.

<details>
<summary>Prefer Terminal? Download and verify Foldbar 2.9 with curl</summary>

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

[ZIP download](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar-2.9-macOS-arm64.zip) · [Checksums and release notes](https://github.com/CassioRoos/Foldbar/releases/tag/v2.9.0) · [Try folding your first icon](docs/TOUR.md#1-fold-one-icon)

### How do I check for updates?

The 2.9 download needs a manual upgrade first. In the **2.9.1 source build**, right-click the arrow and choose **Check for Updates…**. If you’d like Foldbar to check once a day, turn that on in **Updates…** in the sidebar. You decide when to [download and install a new version](docs/GUIDE.md#software-updates).

## A few things to try next

[Stats](#what-are-those-numbers) · [Gestures](#what-if-you-could-draw-a-circle-to-open-notes) · [Keep Awake](#keep-a-download-running) · [Activity](#did-my-build-finish)

### What are those numbers?

After clearing out all those icons, I went ahead and put two things back. 😄

**CPU and RAM** give you a quick idea of how busy your Mac is. Click the numbers to see all 12 readings. If your Mac feels slow and RAM looks high, check **Memory pressure** before you start closing tabs. A Mac can use a lot of memory and still be doing just fine.

[![System Stats with CPU and memory pinned, a menu bar preview and options for graphs and refresh speed](docs/images/stats.png)](docs/TOUR.md#5-see-what-your-mac-is-doing)

Say you’re downloading a big file. Pin **Download** to see the transfer speed, then take it off when you’re done. You can pin up to four readings or have them rotate through the same spot.

You can also [pick your own colors and limits](docs/TOUR.md#6-decide-what-deserves-a-warning) for each reading. Want a heads-up when storage gets low? Turn on an alert for **Storage free** and choose how long it needs to stay low before the arrow lights up.

### What if you could draw a circle to open Notes?

Or draw a check mark to open your favorite app? You get five shapes to start with, and you can draw your own with **Add symbol**.

Open **Trackpad Map** and look for **Practice** under the map. A new install already starts there, so you can try things without launching apps or changing the volume. If you’re coming from an earlier version, Foldbar keeps the mode you had. **At launch** sets where it starts next time.

![Trackpad Map in Practice with the finger marker on the brightness strip and Top 1 selected for editing](docs/images/trackpad.png)

*This is an example layout. Top 1 comes ready to take an area screenshot. The other seven buttons and the symbols are yours to assign.*

Move a finger across the built-in trackpad with the map in front. The white dot follows your finger. Try going all the way into a corner. The left edge controls volume and the right controls brightness, all the way up and down. Click either strip to swap them around or use one for scrolling.

Now click **Circle**, choose **Notes**, and press **Control–Option–G** to open the on-screen Gesture Pad. Draw a circle in the middle. Practice shows you what would open. Switch to **Live** and draw it again to open Notes.

You can also use the physical trackpad without opening the pad. Lift your fingers, hold **right ⌘** until the cue appears, draw your circle and release the key. Changed your mind? Press any other key to cancel. Want that circle to do something different in another app? [Give that app its own layout](docs/TOUR.md#4-draw-a-shortcut).

Happy with your layout? Use **Backups…** in the sidebar to [save a copy](docs/GUIDE.md#backups) so you won’t have to redraw your custom symbols on your next Mac.

### Keep a download running

Right-click the arrow and choose **Keep Awake → 30 minutes**. You can let the display go dark while the Mac keeps working.

If you’re guessing how long the download will take, set a five-minute reminder in **Keep Awake** settings. At minute 25, a banner gives you the chance to **Add 15 min** without starting over. [See the timer options](docs/TOUR.md#7-keep-a-download-running).

### Did my build finish?

I’d rather see a little dot on the arrow than keep switching back to Terminal to check.

Open **Activity → Test dot** to see how it works. An orange dot appears on the arrow and an entry shows up in Activity. Dismiss the entry with **×**. If the list is empty and you’re in Practice, you’ll see the blue dot again.

To try it with a real command, open **Connect & test…**, copy the five-second example and run it in Terminal. Once you see **Terminal job finished**, replace `sleep 5` with your own command. A failed job turns the dot red.

Your ordinary commands stay private. A job or Apple Shortcut reports only after you [connect it to Foldbar](docs/GUIDE.md#terminal). Activity also keeps track of timer reminders and stat alerts. You can snooze those alerts during a meeting and still get the result of your build.

## Want to see how it works?

Pick a feature in the [code map](docs/ARCHITECTURE.md) to find its Swift files and tests. For example, [Layout.swift](Sources/Foldbar/Gestures/Layout.swift) decides whether a touch belongs to a button or a side strip. [LayoutTests.swift](Tests/Gestures/LayoutTests.swift) shows what should happen at the corners.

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
- **Found a security problem?** Please [report it privately](SECURITY.md).

## Privacy and compatibility

Foldbar stores preferences on your Mac and has no analytics. A manual or opt-in daily update check contacts GitHub for the latest public release. It sends no settings, gesture data or system readings. Raw touches and chart history stay in memory. The Activity list clears on quit. Any program running on your Mac that knows Foldbar’s event channel can add a “finished” or “failed” entry. It can’t add its own text. Opening a website or launching another app uses that destination’s own privacy settings.

Physical zones depend on an undocumented built-in trackpad interface. Brightness and media control also use undocumented interfaces and can change with macOS updates. The on-screen Gesture Pad works with a mouse. **Page scroll** needs Accessibility access to scroll other apps. Leave that option off if you prefer. Check **Setup Check** for conflicts and [the troubleshooting guide](docs/GUIDE.md#review-and-troubleshooting) for fixes. The screenshot action may make macOS ask for Screen Recording permission.

## License

[MIT](LICENSE) © 2026 CassioRoos. Keep the copyright and permission notice when sharing copies or substantial portions of the software.
