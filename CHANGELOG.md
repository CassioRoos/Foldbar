# Changelog

## 2.9.1 · Unreleased

**Folding**

- The first launch opens Settings on the Menu Bar page with three steps for hiding an icon.
- Clicking the arrow during a hover preview keeps the icons open.
- Auto-hide waits while a menu from another app is open.
- Foldbar no longer opens Settings by itself when an automatic hide can’t run.
- The button for Apple’s settings is now called **macOS Menu Bar Settings…**.
- There is an experimental folding path for macOS 27. It hasn’t been tested on a Mac running macOS 27, which still isn’t supported.

**Settings and accessibility**

- The Settings window can be resized, and Menu Bar comes first in the sidebar.
- Warnings use an icon and full-contrast text. Urgent events differ by shape as well as color.
- VoiceOver can open the Foldbar menu, the dashboard and Settings from the arrow.
- The Keep Awake banner waits while your pointer is over it. You can also add 15 minutes from Activity.
- Undo, Close and Quit work from the keyboard in Settings.
- Setup Check also checks the divider and arrow.

**Gestures**

- New installs start in Practice. Existing users keep their mode.
- Shortcuts that use the activation key no longer start gestures. Another key press cancels a hold, and so does a click before the gesture starts.
- Edge strips need a mainly vertical slide and a fresh touch. Cancelling or interrupting a slide puts the level back.
- Tilted symbols are recognized more often, and a square no longer counts as a circle.
- Assigning, clearing and deleting in Trackpad Map can be undone.
- Gesture Pad has a Symbols menu for running a symbol without drawing it.
- If a new shortcut is taken, Foldbar keeps the old one.
- A hold falls back to the pointer when the trackpad isn’t available.
- The mode controls moved from the sidebar to the Trackpad Map page.

**Stats, Activity and backups**

- Download and Upload stay correct after more than 4 GB of traffic. A dash replaces a misleading zero when there’s nothing to compare.
- The dashboard opens fully below the menu bar. Its top readings were cut off when you clicked the numbers.
- CPU use no longer drops out for a moment at the 1-second refresh.
- GPU use no longer starts with a misleading first value.
- Alert cooldowns include time asleep, and editing a rule’s timing or switching to a plain color doesn’t repeat an alert.
- Presets and resets for the bar have an Undo button.
- Settings from a different version keep every value Foldbar can still read.
- The battery alert waits until your Mac is on battery power.
- One missing app no longer blocks a backup, a restore or recovery. Foldbar lists it and leaves it unassigned.
- Names with emoji or invisible characters no longer block a backup or a restore.
- A Terminal job you interrupt with Control–C now reports instead of disappearing.

**Updates**

- Check for a new version from the arrow menu, or turn on a daily check.
- Update checks keep working if the GitHub repository is renamed.
- A connection problem and an error from GitHub have separate messages.

**Under the hood**

- The app is signed with the hardened runtime, and builds of the same source match byte for byte.
- There is a script for notarizing a release. The project doesn’t have the Apple certificate it needs yet.

## 2.9.0 · 23 December 2026

The first public release. [Downloads and notes](https://github.com/CassioRoos/Foldbar/releases/tag/v2.9.0).
