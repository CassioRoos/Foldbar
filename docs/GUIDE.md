# Foldbar user guide

[Home](../README.md) · [Picture tour](TOUR.md) · [First code change](../CONTRIBUTING.md) · [Changelog](../CHANGELOG.md)

This guide describes 2.9.1, which isn’t released yet. Screenshots are from 2.9 and may differ in small details.

## Menu bar

- The first time you open Foldbar, Settings opens on the **Menu Bar** page with three steps for hiding your first icon. The sidebar lists **Menu Bar**, **System Stats**, **Keep Awake**, **Activity**, **Trackpad Map** and **Setup Check**. You can resize the window, and longer pages scroll.
- **Control–Option–B** shows or hides your icon group. You can also click the arrow.
- Hover for a moment to preview the icons. In Manual mode this preview closes five seconds after you leave the bar. Click the arrow during a preview to keep the icons open. The hover timer pauses while settings or the pad is open.
- With the group visible, hold the **left Command** key and drag movable icons to the left of the thin divider. Keep the arrow on its right. Use the left key because right Command is the usual gesture key. The picture in Settings is an example.
- If Foldbar can’t hide the icons automatically, it leaves them showing and tries again later. It never opens Settings by itself for this. When you click to hide them and something is in the way, Settings explains what to move.
- Change shortcut combinations, hover, auto-hide delay and login startup under **Menu Bar**. If a shortcut is in use, Foldbar keeps your previous one and tells you. Free the combination in the other app, then choose it again. If the arrow is out of reach, open Foldbar again from Applications, go to **Menu Bar** in Settings and choose **Show icons**. Run only one copy of Foldbar, because a folded copy pushes the other off the screen. Quitting removes the spacer. macOS retains the order of your icons. **macOS Menu Bar Settings…** opens Apple’s own switches for individual apps.

## Software updates

Available from version 2.9.1. Right-click the arrow and choose **Check for Updates…** to check now. To view your last result or change the schedule, open **Updates…** in the settings sidebar.

<img src="images/updates.png" width="490" alt="Foldbar update settings showing the installed version, an unchecked daily check option and Check Now">

- **Check automatically every day** starts off. Enabling it checks immediately if a check is due. Foldbar checks again about 24 hours after the last attempt while running, or the next time you open it if a check is overdue.
- A newer stable version appears in the arrow menu and the sidebar. Open the update window and follow its link to GitHub to review the release notes. Foldbar never downloads or installs a replacement automatically.
- **To update**, download the DMG, quit the running copy and drag Foldbar into the same Applications folder. Open the new copy and check the installed version. Quit ends active Keep Awake sessions. Save a backup before updating if you want a separate copy of your preferences. macOS may block the new copy until you choose [Open Anyway](../README.md#install-foldbar) again.
- **If a check fails**, the last successful check time stays visible. **Couldn’t reach GitHub** means a connection problem, so try again when you’re online. If GitHub answers with an error or limits requests, wait and retry later.
- **Privacy.** Checks request the [latest public release](https://api.github.com/repositories/1509336398/releases/latest) from GitHub. The number identifies this repository and stays the same if it is ever renamed. GitHub receives normal connection information, including your IP address. Foldbar sends no app settings, touch data, performance readings or credentials. It stores your choice, check times and the latest release tag locally.

## System Stats

Click **the numbers** beside the arrow for a dashboard of 12 live readings. Click **the arrow** to show or hide your group as before. Right-click either part and select **System Stats** to customize it. If the item disappears in a crowded menu bar, reopen Foldbar in Applications and choose **System Stats**.

- **Pick one to four readings.** Click a card to pin or unpin it. The small chevrons beside each pin change the order. Keep one pinned when the display is on. To change the last one, add the replacement first.
- **Presets** include Essentials, Performance, Network and Laptop. **Reset all bar options** brings back CPU and RAM, stacked with mini graphs. It also resets refresh, units, labels and rotation. Your colors and alerts stay. After a preset or reset, **Undo** stays available for 20 seconds or until you change another bar option.
- **Stacked** pairs readings in columns. **Inline** uses larger text. **Rotate** cycles through the pins every 5, 10, 20 or 30 seconds. Foldbar measures the available width on the current display and respects the camera cutout. It leaves some room for revealed icons. When space runs out, it switches to compact labels without graphs, then to the arrow alone. When room returns it tries your original choice again. Try Rotate if other icons are getting squeezed.
- **Labels and units** can use text or symbols, RAM percentage or GiB and network bytes or bits per second. Short labels in the bar use G for GiB of memory and GB of storage.
- **Refresh** offers 1, 2, 5, 10 and 30 seconds. On battery, the default setting raises intervals below five seconds to five. Storage and battery readings refresh about every 15 seconds or at the next sample. GPU sampling runs when GPU is pinned, when its alert is on or when a stats view is open.
- **History** includes up to 60 samples in the dashboard and 24 in the menu bar. Each chart spans the available samples. No monitoring history is written to disk or sent to a service. To stop sampling, turn off all stat alerts and **Show in menu bar**, then close the dashboard and settings.

### Stat colors

Right-click the arrow and choose **System Stats… → Colors…**. Select any reading on the left, including ones you haven’t pinned. Changes stay in the preview until you click **Apply**. **Cancel** discards the entire draft.

1. Choose **Color by**. For a reading in Monochrome, choose **Thresholds** to reveal its three bands. **Fixed color** uses one swatch at every level.
2. Click a swatch to open the macOS color picker. The six-digit code beside it is the selected sRGB color. Foldbar adjusts brightness for contrast where needed. The live preview shows the resulting shade and current band. The preview keeps the last valid limits while you correct an invalid entry.
3. Enter the Warning and Critical limits. Each takes effect at equality. Battery and free storage trigger at or below a limit. Other numeric readings trigger at or above it. A decimal point or comma works. Enter numbers without thousands separators.
4. Choose **Palette** to change just this reading. For the older CPU look, choose **Red to violet**. The fade runs from your Critical color to violet at 100%. For the previous CPU transition points, enter 50 and 85.
5. Use **Reset** for one reading or **All readings** to restore recommended settings, choose monochrome, or turn on green, yellow and red everywhere. **Apply** saves the draft locally. Resetting the monitor layout separately leaves your color choices intact.

| Reading | Warning | Critical | What controls it |
| --- | --- | --- | --- |
| CPU | 70% | 90% | Average of up to three samples. Switch to Thresholds for the latest sample. The number always shows the latest value. |
| GPU | 70% | 90% | Current utilization |
| Memory | Warning | Critical | macOS memory pressure. Switch to Percentage for editable 80% and 95% limits, even if the bar shows GiB. |
| Memory pressure | Warning | Critical | macOS supplies three states. Choose their colors directly. |
| Swap used | 2 GiB | 6 GiB | Amount in use |
| Storage free | 50 GB | 20 GB | Space remaining |
| Battery | 20% | 10% | Charge remaining |
| Thermal state | Serious | Critical | Choose starting states from Fair, Serious and Critical. The first must precede the second. |
| Load average | 1 × logical cores | 1.5 × logical cores | One-minute load. On a 10-core Mac these start at 10 and 15. |
| Download and upload | 10 MB/s | 50 MB/s | Each starts in Monochrome. Set each independently in decimal megabytes per second, even with a bits/s display. |
| Uptime | 24 hours | 168 hours | Starts in Monochrome. Set limits in hours. |

The defaults are visual cues. Sustained work can legitimately use 100% of the CPU. Memory pressure and thermal state come from macOS. High throughput and long uptime have no inherent severity, so these readings start neutral. A dash means there’s no usable measurement, for example while the network changes or just after GPU sampling starts. It stays neutral. Color changes never send alerts.

**Color** selects numbers, graphs or both for the menu bar, dashboard and settings cards. The current band colors the whole trend line. Graphs alone will show no bar color when mini graphs are hidden. **Bar text** defaults to Automatic. If the wallpaper makes labels difficult to read, choose Light text for a dark background or Dark text for a light one. Dashboard icons identify the category. Warning triangles, critical octagons and text in the tooltips identify the band independently of hue.


### Sustained alerts

Open **System Stats → Alerts…**. All alerts start off. Select **Warning** for either warning or critical readings, or **Critical** for the highest band only. Set the time a reading must stay in that range and the minimum time between alerts. Click **Apply**. For example, choose a one-minute warning for Storage free and a 15-minute cooldown. A short dip below the limit won’t light the arrow.

- Change the limits in **Colors…**. Fixed color and Monochrome use their saved thresholds. Pressure uses the macOS states. If you want RAM to follow pressure, keep Memory set to Memory pressure.
- An alert appears in Activity and on the arrow. It can repeat only after the reading recovers and the cooldown passes. Cooldown includes time your Mac spends asleep. Changing the time or cooldown doesn’t repeat an alert you already received. Clearing Activity leaves the rule armed for a future incident.
- Crossing the limit starts a timer. The alert waits for a confirming sample, so slow refresh rates can delay it. Missing data and sleep interrupt the pending interval. Enabled alerts keep sampling even if a reading is unpinned or the numbers are hidden.
- The Battery alert waits until your Mac is running on battery power. A low battery that’s charging stays quiet.

### Snooze stat alerts

Right-click the arrow and choose **Snooze stat alerts**. Choose 15 minutes, one hour, tomorrow at your chosen local time, or the saved custom duration. The preferred choice appears first. During a pause the menu shows when it ends and offers **Resume stat alerts**. Selecting another duration restarts the pause from now.

In **Activity → Snooze → Snooze settings…**, choose the preferred duration, the custom length in whole minutes (1–10,080) and the local time for **Until tomorrow**. The initial choices are one hour, 45 custom minutes and 8 a.m. tomorrow. **Save** preserves the settings without starting or extending a pause. **Save & snooze** starts the preferred option. **Save & restart** replaces an active pause. The same controls are available under **System Stats → Alerts…**.

A snooze pauses new stat events only. Graphs and colors keep updating. The current dot and previous events remain until dismissed. Terminal jobs, Shortcuts, Keep Awake reminders and timer expiration still work. If no alert rules are enabled, there is nothing to mute.

A pause lasts until its original end time, even after you close and reopen Foldbar. When it ends there is no backlog. A new condition must remain past its limit for the configured duration after resuming. Already reported conditions still need recovery and cooldown.

### Reading the dashboard

| Reading | What it tells you |
| --- | --- |
| CPU / GPU | CPU is the share of busy time across all logical cores. GPU is a driver snapshot that may be unavailable on another Mac. |
| Memory / pressure / swap | Memory estimates the portion used by anonymous, wired and compressed pages, less purgeable memory. Check the macOS pressure level and swap alongside it. A high percentage alone may be normal. |
| Storage free | Free space on the data volume in decimal GB. Finder may also count space it can reclaim. |
| Download / upload | Combined transfer rates on active en interfaces, typically Wi-Fi and Ethernet. These include local traffic and exclude VPN tunnel interfaces to reduce double counting. |
| Battery / thermal state | Current charge and power source, and the macOS thermal category. Thermal state does not measure degrees. |
| Uptime / load average | Time since boot including sleep, and the one-minute load average. Load measures the average number of tasks competing for CPU time. |

A dash means a reading is unavailable or needs a second sample. Open **Activity Monitor** from the dashboard to investigate individual processes.

## Trackpad Map

Right-click the arrow and choose **Trackpad Map**. From the Gesture Pad, choose **Edit Map**. The map shows your actual saved layout. Click any button, symbol or side strip to edit it below the diagram. Every change saves locally.

- **Buttons and symbols** — select a tile, then use the menu below the map to assign an action or choose an application. **Clear** removes the assignment without deleting the symbol. Press **⌘Z** to undo an assignment, a clear or a deleted symbol while Settings is open.
- **Custom symbols** — choose **Add symbol** in the center, name your shape, draw it, then save. Scroll inside the center if the library spans more rows than the map can show. Select a custom symbol and use the trash button to delete it.
- **Side strips** — select an edge to change its function, sensitivity or direction. The map shows what each edge does and which direction raises the level.
- **Size and activation** — use the controls under the map. Row height and side width update the diagram as you drag.

### Profiles and the symbol library

Open the **Profile · Default** menu on the map. **Add application…** copies the Default layout, including the trigger, zones, symbols and assignments. Edits stay in the selected profile. When the map is in front it uses the profile you are editing. In other apps, Foldbar uses the matching app profile or falls back to Default. It keeps no app usage history.

The profile menu lets you pause automatic switching, reset an app to the current Default layout, or remove its profile. **Map only** means that the selected profile is available for testing in the map while automatic switching is off. The overlay and Gesture Pad identify the profile in use. A foreground change cancels a gesture in progress.

**Trackpad Map → Symbol library & test…** combines the searchable library with a drawing test. Click a symbol to edit it back on the map. Drawing in this test never launches actions. Choose **Add symbol** on the map to create a new one.

**Setup Check** reports shortcut registration conflicts, similar saved strokes and assigned apps that are missing. Select a profile to check its bindings. **Check again** retries the shortcut registrations. Identical app destinations on different buttons are allowed. A clean check cannot guarantee that every hand-drawn variation will match.

### Reconnecting the trackpad

The device stream is checked after startup and retried after interruptions. When the built-in trackpad is unresponsive, use the circular arrow beside the map status and lift the activation key before trying again. The on-screen Gesture Pad remains available. If the trackpad still doesn’t answer, a hold uses the pointer for center symbols and Foldbar tries the trackpad again after a minute. You can also turn Physical zones off to always draw with the pointer.

## Choose a gesture mode

- **Live** runs the assigned actions. The activation key works with the map open. Touching the trackpad without the key only updates the map.
- **Practice** is where new installs start. If you’re updating, Foldbar keeps the mode you had. It previews gestures on both the physical trackpad and on-screen pad. A blue dot on the menu bar arrow indicates Practice when there are no activity alerts. Your settings, including manual Keep Awake controls, still work.
- **Go Live** at the top of the page or **Live** under the map switches back immediately. You can also right-click the arrow and choose **End Practice · Go Live**. Changing modes cancels an unfinished gesture. **Done** closes the window and leaves the mode unchanged.
- **At launch** chooses the mode for the next time Foldbar starts. The current mode and startup preference are independent. Both controls are under the map on the **Trackpad Map** page.
- The canvas in **Symbol library & test…** always tests recognition only.

## Live touch preview

Bring the Trackpad Map to the front and leave **Physical zones** on. Rest one finger on the built-in trackpad without pressing down. The white dot follows your finger, the mint outline follows the current zone, and the blue tile stays selected for editing. Preview works without holding a key. Lift your finger to clear the highlight. A second finger hides the marker. Moving across the map never activates an assignment. Normal macOS cursor movement and clicks still apply.

The status changes from **Ready for touch** to a zone name and then **Touch detected** when you lift. Switching apps, closing the window or leaving the map stops the preview. Hold your activation key to practice or run a gesture according to the mode you selected. The footer shows the result. During a gesture, the first zone owns the action even when the preview crosses a boundary.

## Test an application button

In **Live**, click an assigned application tile and choose **Try**. This launches the selected destination directly. **ChatGPT app** opens the installed application and **ChatGPT Web** opens chatgpt.com in the default browser. You can also use **Choose Application** to select any installed application.

The text underneath the map gives a suggested touch point based on the current strip width. At the default 14% side width, Top 4 spans 68% to 86% across the trackpad. Aim about three quarters of the way across, close to the upper edge.

## Select a screenshot area

In Live mode select **Top 1** in the map and click **Try** to close settings and start a real screenshot. Drag a rectangle over the area to capture, or press Esc to cancel. Foldbar uses the macOS screenshot destination. macOS may ask for Screen Recording permission the first time. You can also click **Select area** on the Gesture Pad or use the physical Top 1 gesture. Top 1 starts just to the right of the left strip. The upper-left corner belongs to the strip. The keyboard equivalent is Shift–Command–4.

## Learn the layout

| Location | Initial behavior |
| --- | --- |
| Top row | Four equal zones between the two side strips. Top 1 starts area selection. The other three start empty. |
| Left edge, full height | Slide one finger up to raise volume or down to lower it. |
| Center | Draw a symbol in one stroke. Symbols start without assignments. |
| Right edge, full height | Slide up to raise brightness or down to lower it. |
| Bottom row | Four equal zones between the strips, initially unassigned. |

**Configure an edge.** Click the strip in the map and choose **Volume**, **Brightness**, **Page scroll** or **Off**. Each side has its own direction and sensitivity. The strips own all four corners, including when set to Off. The center space is divided into four buttons per row. The default side width is 14%, so Top 1 covers 14% through 32% of the trackpad width.

**Page scrolling.** Place the pointer over the page you want to scroll. Hold the activation key, then slide vertically on the assigned physical edge. The system pointer can move too. Live page scrolling requires macOS Accessibility access for the installed Foldbar app. Foldbar checks for access only when configuring or using scrolling, and never grants it. After an update macOS may treat Foldbar as a different app. If scrolling stops, remove Foldbar from the Accessibility list in System Settings and add it again. If you prefer to keep it off, the other assignments still work. The on-screen pad identifies a scroll strip but does not scroll other apps.

**Practice first.** Choose **Practice** under the map. With your fingers off the trackpad, hold the right Command key for about a third of a second. Wait for the practice message. Touch the trackpad lightly with one finger, then release the key to finish. In practice mode the map footer or overlay shows your selection without launching anything or changing levels.

**Go live.** Choose **Live** under the map. Hold right Command until the footer changes or the overlay appears. Touch a button zone without pressing down and release the key to run it. For a level adjustment, start anywhere on an edge and slide mainly up or down. A mostly sideways movement does nothing. Changes happen as you move. The initial zone owns the gesture, so you can slide past a row without triggering a button. Start each new gesture with a fresh key hold and a fresh touch. If a finger was already resting on the trackpad, lift it first. Pressing any other key, pressing down on the trackpad or adding a second finger cancels a pending action. If you cancel a slide before lifting your finger, the volume or brightness goes back to where it started. Raising the volume also unmutes the output. Symbols can tilt by up to about 20 degrees. The system pointer can move as you draw. Normal macOS tap-to-click and other system gestures may still apply.

**Use the on-screen pad.** Press **Control–Option–G** to open it. Click a cell, drag a side strip or click and drag a symbol in the center. Press Escape to close it. The **Symbols** menu runs any symbol without drawing, which also works from the keyboard. You can use this pad with a mouse and with physical zones switched off.

## Compatibility

**macOS 27 isn’t supported yet.** Foldbar hides icons by making one menu bar item very wide, and macOS 27 drops an item that size. Trackpad gestures are limited to macOS 26. The source includes an experimental way to fold on macOS 27 that nobody has tested on a real Mac, so please don’t count on it. Stay on macOS 26 for now if you rely on Foldbar.

Physical zones use an undocumented macOS 26 trackpad interface. The trackpad stream runs while previewing the focused map or holding the trigger. Foldbar stops processing contacts when both are inactive and allows a short delay for hardware shutdown. The layout, chosen applications and saved custom symbols stay local. Raw touch sessions are not written to disk.

The on-screen pad is the fallback if the device is unavailable. Brightness and media control also use undocumented local macOS interfaces. Show Desktop uses Mission Control's desktop launch mode. These integrations may change with operating system updates. Play/Pause needs a compatible player.

## Backups

Click **Backups…** in the sidebar. Export a JSON file to save layouts, symbols, profiles, shortcuts, stat choices, snooze preferences and timer reminders. **Restore from file…** lets you review changes and the resolved local app destinations before applying anything. Restore only settings you trust. Saved actions can run immediately in Live mode.

Foldbar validates the file and saves one local recovery copy before each restore. **Preview previous settings** lets you undo the most recent restore. The recovery copy is replaced each time. Keep a separate export for older versions. An app that’s missing from this Mac doesn’t block a backup, a restore or recovery. An export names any app it couldn’t find. A restore shows the missing apps in the preview and leaves those gestures unassigned.

The file includes app identifiers and saved symbol shapes. It excludes activity, monitoring history, live touches, active timer state, login registration and permissions. Restoring preserves the current gesture mode, timer deadline and active snooze. A reminder already sent for a deadline will not repeat. Foldbar 2.8 files restore with your current snooze and reminder preferences. Foldbar 2.9 can open files from 2.9.1 if every assigned app is installed on that Mac. Foldbar 2.8 can’t. The restored launch preference applies the next time Foldbar starts.

## Keep Awake

- Choose **Keep Awake** in the sidebar or right-click the arrow. Start a session for 1, 5, 10, 15 or 30 minutes, 1, 2 or 5 hours, or **Until stopped**. A green dot indicates an active session when there are no activity or Practice indicators.
- Enter a custom duration from 1 to 10,080 minutes (seven days). **Start timer** uses that duration once. **Set as default** saves it for the Start button, quick menu and **Toggle Keep Awake** gesture. The initial default is 30 minutes. Selecting a duration while active replaces the existing timer. **+15 min** extends the existing deadline.
- The Mac stays awake during a session. Turn **Keep the display awake too** off to allow normal display sleep. Enable **Start a session when Foldbar launches** for automatic activation and **End the session when the Mac goes to sleep** if desired. Both are off initially. This launch option is separate from **Menu Bar → Open at login**.
- Closing the lid or explicitly choosing Sleep can still put the Mac to sleep. Quitting Foldbar ends its assertion, so **Quit Foldbar** in Settings asks first during a session. Other apps and Terminal commands can keep their own sessions active.

### Remind me before Keep Awake ends

Open **Keep Awake → Reminder before timer ends**. Choose Off, a preset from 30 seconds through one hour, or **Custom…** for a lead in hours, minutes and seconds. Custom leads must be at least one second and less than seven days. **Options…** lets you choose the lead and whether to show a banner. Use **Preview banner** before applying. A preview never extends a session or adds an event.

With a 30-minute timer and a five-minute lead, expect the reminder 25 minutes after starting. One Activity entry lights the arrow. In addition, the banner, on by default, appears for up to 15 seconds near the top-right of the screen with your pointer. It shows the deadline and an **Add 15 min** button, and stays while your pointer is over it. If you miss it, use **Add 15 minutes** beside the reminder in **Activity**. The banner is drawn by Foldbar and needs no Notification Center permission.

- A session needs more time remaining than the selected lead. A five-minute or shorter session skips a five-minute reminder. Try a 30-second lead with a one-minute timer. **Until stopped** never triggers a reminder.
- The reminder is sent at most once per deadline. Changing the lead before it fires can move its time. Extending the session creates a new deadline and can schedule a fresh reminder. Stopping or replacing the session dismisses the old banner.
- If the Mac sleeps through the reminder, Foldbar checks the time on wake. It skips the reminder if the session has already ended.
- **Activity → Keep Awake → Expiry** controls the separate event when a timer finishes. Disabling that switch leaves the advance reminder available. Turning off the banner leaves the Activity entry and dot.

## Activity

Activity is a short event log. It answers “Did the task I connected finish?” The separate **System Stats** dashboard answers “How is my Mac performing?” Foldbar does not read Notification Center, messages, terminal history or other apps’ unread counts.

**Try it in ten seconds.** Open **Activity → Test dot**. An orange dot appears on the arrow and a test row appears in the list. Dismiss the row with its ×. Open **Connect & test…** to try an actual success signal, an intentional failure or the command used by Apple Shortcuts. The panel reports whether Foldbar received it. These tests add real entries to the local list.

| Arrow dot | Meaning |
| --- | --- |
| Orange | Latest event is a successful job, completed shortcut, Keep Awake reminder, expired timer, stat warning or test. |
| Red | Latest event is a failed job or critical stat alert. |
| Blue | Practice is on and the list is empty. |
| Green | Keep Awake is on, Practice is off and the list is empty. |
| No dot | No recent events or active mode to display. |

The newest event wins. Dismiss it to reveal the previous one, or **Clear list** to remove all events. The arrow’s right-click menu shows the latest four. Up to 20 events stay in memory until you quit. Clearing events does not change timers or alert settings.

**What needs setup?** Keep Awake reports advance reminders and timed expiry independently. Stopping a timer manually produces no event. Stats require an enabled alert. Terminal and Shortcuts require both the switch and the commands below. The switch only lets Foldbar receive a signal. An ordinary command or shortcut sends nothing by itself. The signal contains the result type, never command text or output. macOS lets any program running on your Mac use this channel if it knows the name, so treat an entry as a hint and not as proof. A program can only add one of the known results, never its own text.

### Terminal

These examples assume you moved Foldbar into /Applications. Use **Connect & test…** to get the correct path if your copy lives elsewhere.

Use this wrapper before a command to report its exit status. The app must be running. **Activity → Connect & test…** copies a command with your installed path. Replace `sleep 5` with your command and arguments. The wrapper preserves the exit code. If you stop a job with Control–C, it reports as failed unless the command itself finishes cleanly.

```sh
"/Applications/Foldbar.app/Contents/Resources/after-job" sleep 5
```

### Apple Shortcuts

Add **Run Shell Script** as the final action of a shortcut you choose and paste this line.

```sh
"/Applications/Foldbar.app/Contents/MacOS/Foldbar" --signal shortcut
```

## Building from source

Quit any running copy before opening a new build. For a local rebuild on Apple silicon with Swift 6.2 and the macOS 26 SDK, run `./build.sh` at the repository root. This creates a locally signed app in `build/Foldbar.app` and replaces an earlier build there. No third-party libraries are required.

Run `./test.sh` in that directory for parallel tests covering gesture routing, profiles, display fit, alerts, settings recovery, live readings, reminder timing, snoozes and activity. The integration test briefly creates and ends Keep Awake sessions. It uses an isolated event channel.

## Review and troubleshooting

- If a gesture previews without running, check **Gesture mode**. It’s under the map on the **Trackpad Map** page and changes the current session. **At launch** beside it takes effect on the next app start.
- If a corner selects volume or brightness, move inward to the button row. Hold the activation key before touching the trackpad. Touch lightly and release the key. Pressing down, typing or moving out of a button can cancel the gesture.
- A click on a tile in Trackpad Map selects it for editing. Use **Open Gesture Pad** to click a button directly. If the button works there, check the physical zone and hold delay.
- If a timer ends and the display stays on, check for another utility or Terminal job preventing sleep. The built-in command `pmset -g assertions` lists active requests.
- Check the physical edges after a macOS update, especially the four corners. Try Practice first. The gesture handler ignores extra fingers and rejects a moving button tap. Once you lift your finger, a volume or brightness change stays.
- If no event arrives, verify that Foldbar is open, the source switch is on and the task actually reached the signal command. Use **Connect & test…** to check the path.
