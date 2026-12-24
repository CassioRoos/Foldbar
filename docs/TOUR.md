# A tour of Foldbar

[Home](../README.md) · [Download](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg) · [Full guide](GUIDE.md)

Start with one icon, one gesture and one useful reading. The examples use sample assignments, readings and events. The screenshots are from 2.9, so a few details differ from the 2.9.1 steps described here. You can follow the tour without a physical trackpad.

[Menu bar](#1-fold-one-icon) · [Gestures](#2-find-your-finger) · [Symbols](#4-draw-a-shortcut) · [Stats](#5-see-what-your-mac-is-doing) · [Timers](#7-keep-a-download-running) · [Activity](#8-read-the-dot) · [Checks](#9-check-and-save-your-layout)

## 1. Fold one icon

Right-click the arrow and choose **Foldbar Settings… → Menu Bar**. If the button says **Show icons**, click it first. Now hold the **left ⌘** key and drag a movable icon in the Mac’s menu bar to the left of the thin divider. Leave the arrow on the right. The picture inside settings shows where things go.

![Menu Bar settings showing the foldable group in blue, the divider and the arrow](images/menu-bar.png)

Click the arrow or press **Control–Option–B**. Your icon disappears. Repeat to bring it back. Keep essentials such as Wi-Fi on the right. **Reveal on hover** gives you a quick peek, and a click on the arrow keeps the icons open. **Open at login** starts Foldbar when you sign in.

## 2. Find your finger

Choose **Trackpad Map** and look under the map. New installs start in **Practice**, which only previews gestures. If you’re updating from an earlier version, click **Practice** to try this safely. **At launch** separately chooses how the next session starts.

![A white touch marker and mint outline identify the right strip while the blue Top 1 tile remains selected for editing](images/trackpad.png)

With the window in front and **Physical zones** on, slide one finger lightly over the built-in trackpad. The white dot follows your finger. The mint border shows the zone under it. The blue tile is the one you’re editing. Moving the dot alone won’t run an action.

- **Top and bottom** each have four buttons. Click a tile, then choose an action or **Choose Application…**. Only Top 1 has a button assignment on a fresh install.
- **Left and right** run all the way to the corners. They start as volume and brightness. Click either to change its function, sensitivity and direction. Page scrolling needs Accessibility access.
- **Center** recognizes drawings. The five starter symbols begin unassigned.

## 3. Take a partial screenshot

Press **Control–Option–G** for the Gesture Pad. This is also the mouse-friendly way to test your layout.

![Gesture Pad in Practice with Select area in the first position, a drawing surface and two level controls](images/pad.png)

1. In **Practice**, click **Select area**. Look at the footer to confirm your choice.
2. Switch to **Live**. Click **Select area** again. Drag to capture a rectangle or press **Esc** to cancel. macOS may ask for Screen Recording permission.
3. Try the same with your trackpad. With your fingers lifted, hold **right ⌘** until the cue appears. Touch the top row about a quarter of the way across and release the key.

If the volume changes, you started too far left. Each gesture belongs to its starting zone, even when your finger crosses into another one.

## 4. Draw a shortcut

In **Trackpad Map**, click **Circle** and choose **Mission Control**. Open **Symbol library & test…** and draw a circle. The test area shows what it recognizes and never launches the action, even in Live.

<img src="images/symbols.png" width="583" alt="Symbol library with drawing directions, assigned actions and a safe test canvas">

To run it, draw the circle on the Gesture Pad in Live. Use **Add symbol** to save your own single stroke. Want the same shape to do something else while editing photos? Choose **Profile · Default → Add application…**, pick the editor and change the circle in that profile.

## 5. See what your Mac is doing

Click the **numbers** next to the arrow. If they’re hidden, use **System Stats → Open dashboard**.

<img src="images/dashboard.png" width="393" alt="Dashboard of twelve readings including CPU, RAM, graphics, temperature state, power and network throughput">

A high memory percentage can be fine. Check **Memory pressure** to see how well the Mac is coping. For an individual process, click **Activity Monitor**. A dash means the sensor is unavailable or waiting for another sample.

![System Stats shows CPU and Memory pinned above the grid and a stacked menu bar preview](images/stats.png)

Click **Customize…** and pin **Download** while a file transfers. Pick up to four readings. **Stacked** saves space, **Inline** uses bigger type, and **Rotate** cycles through your choices. Foldbar can hide the graphs or show just the arrow when the menu bar gets crowded.

## 6. Decide what deserves a warning

Open **Colors…** and select CPU. The default number is live and its color follows up to three samples. Warning starts at 70% and critical at 90%. Click a swatch, set your own limits and check the preview before you choose **Apply**.

<img src="images/colors.png" width="727" alt="CPU color editor with green, yellow and red bands, editable thresholds and a violet fade option">

Color changes alone are silent. To get a dot, open **Alerts…**. Try **Storage free → Warning** for one minute. With the default limits, free space must stay at or below 50 GB long enough for a confirming sample. Alerts start off.

<img src="images/alert.png" width="716" alt="Stat alerts showing each reading’s limits, trigger level, duration and cooldown">

For quiet time, choose **Activity → Snooze → Snooze settings…**. **Save** changes your preference. **Save & snooze** also starts the pause. The graphs, connected jobs and timer reminders keep working.

<img src="images/snooze.png" width="478" alt="Snooze settings showing a one-hour default, a custom duration and a time tomorrow">

## 7. Keep a download running

Go to **Keep Awake**. Choose a five-minute reminder, then start a 30-minute session. After 25 minutes, you get an Activity entry. The banner is on by default and lets you add 15 minutes.

![Keep Awake settings with a default duration, a five-minute reminder and separate options for display sleep and startup](images/keep-awake.png)

Turn off **Keep the display awake too** if only the Mac needs to stay awake. Closing the lid or explicitly choosing Sleep can still put it to sleep. A reminder needs a timed session longer than the lead you selected.

## 8. Read the dot

Open **Activity → Test dot**. An orange dot appears on the arrow. Dismiss the test row with **×**. You’ve just tried the whole event flow.

![Activity shows connected sources, a dot legend and example job, shortcut and reminder entries](images/activity.png)

The newest event sets the color. **Orange** means there’s an event to see. **Red** marks a failed job or critical stat alert. When the list is empty, **blue** means Practice and **green** means Keep Awake when Practice is off.

Choose **Connect & test…** to copy a command for your installed app. Run its five-second example in Terminal. Once it finishes, look for **Terminal job finished**. Your own commands report back only when you connect them. Foldbar doesn’t read your Terminal history or other apps’ notifications. [Connect a real job or Apple Shortcut](GUIDE.md#terminal).

## 9. Check and save your layout

![Setup Check with separate diagnostics for global shortcuts, symbols, applications and the trackpad](images/setup.png)

Run **Setup Check → Check again** after changing shortcuts or moving an assigned app. If two shapes look similar, redraw one and try the library test. When you like the result, use **Backups…** to export your settings.

Keep that file private. It can contain app identifiers and custom drawings. Review destinations before restoring a backup. You can preview the previous settings to undo the latest restore.

## 10. Check for a new version

In Foldbar 2.9.1 or later, right-click the arrow and choose **Check for Updates…**. For a quieter reminder, turn on the daily check in **Updates…**. When a new version is available, the arrow menu shows its version number. [See the update controls](GUIDE.md#software-updates).

[Download Foldbar](https://github.com/CassioRoos/Foldbar/releases/download/v2.9.0/Foldbar.dmg) · [Find a setting](GUIDE.md) · [Make your first code change](../CONTRIBUTING.md)
