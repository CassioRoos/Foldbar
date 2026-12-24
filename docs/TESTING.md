# Test Foldbar by hand

[Home](../README.md) · [User guide](GUIDE.md) · [Release checklist](RELEASING.md)

These scenarios cover what the automated tests can’t: a real menu bar, trackpad, display, sleep and VoiceOver. They describe 2.9.1.

- **★ Must pass before a release.** Do these first. They take about half an hour.
- The rest go deeper into each feature. Spread them out if you like.
- When one fails, note its number and what you saw, for example “F6: icons folded while the menu was open”.
- Skip a scenario if you don’t have the hardware, and note that you skipped it.

## Before you start

1. Quit every other copy of Foldbar. Two copies hide each other’s icons.
2. Copy the build you’re testing to **Applications** and open it.
3. Go to **Backups… → Export settings…** and save a file called `Before testing`. You’ll restore it at the end.
4. Have two or three app icons in the menu bar that you can hide.
5. Turn on **Practice** under **Trackpad Map**. The scenarios say when to switch to **Live**.

## Install and move over (I)

| # | Do this | You should see |
| --- | --- | --- |
| I1 ★ | Open Foldbar on a Mac or user account that has never run it | Settings opens on **Menu Bar** with three steps for hiding an icon. The arrow is near the clock and there’s no Dock icon |
| I2 ★ | Restore a backup from your older Foldbar | A preview of the changes first. After **Restore settings**, your gestures, colors, alerts and shortcuts are back |
| I3 ★ | Quit Foldbar and open it again | Your settings are still there |
| I4 | Turn on **Open at login**, then log out and in | Foldbar starts by itself, once |
| I5 | With Foldbar running, open it again from Applications | Settings opens. No second arrow appears |

## Folding (F)

| # | Do this | You should see |
| --- | --- | --- |
| F1 ★ | Hold **left ⌘** and drag an icon to the left of the divider, then click the arrow | The icon disappears. The clock and the icons on the right stay |
| F2 ★ | Click the arrow again | The icon returns to the same place, and its app never stopped |
| F3 ★ | Press **Control–Option–B** twice | The icons show, then hide, or the other way round |
| F4 ★ | Set **Hide after leaving the menu bar** to **Manual**. With icons hidden, rest the pointer on the arrow without clicking, then move away | The icons appear for a peek and hide about five seconds after you leave the menu bar |
| F5 ★ | Rest the pointer on the arrow, and click it during the peek | The icons stay open |
| F6 ★ | Set **Hide after leaving the menu bar** to 3 seconds. Show the icons, open another app’s menu bar menu and wait 10 seconds | The icons stay while the menu is open. They hide after you close it and move away |
| F7 | During a peek, open Settings and click **Hide icons** once | The icons hide on the first click |
| F8 | Drag the divider to the right of the arrow, then click the arrow | Nothing hides. Settings tells you to drag the divider to the left of the arrow |
| F9 | Hide the icons, quit Foldbar | All your icons come back |
| F10 | Hide the icons, quit Foldbar, open it again | The icons hide again shortly after launch |
| F11 | Change **Toggle icons** to **Control–Option–J** and press the new and the old shortcut | The new one works and the old one does nothing |

### Displays and full screen

| # | Do this | You should see |
| --- | --- | --- |
| F12 ★ | Open an app in full screen, move the pointer to the top and click the arrow twice | Icons hide and show as usual |
| F13 | In System Settings, make the menu bar hide automatically, then repeat F1 to F4 | The same results whenever the bar is showing |
| F14 ★ | Connect a second display. Hide and show the icons from each menu bar | It works on both |
| F15 | With 3-second hiding on, open a menu on the second display | The icons stay until you close that menu |
| F16 | Unplug the second display while the icons are hidden | The arrow is still there, and a click brings the icons back |

## Gestures (G)

Use the built-in trackpad. Start with your fingers off it, hold **right ⌘** until the cue appears, make the gesture, then release the key.

### In Practice

| # | Do this | You should see |
| --- | --- | --- |
| G1 ★ | Open **Trackpad Map** and slide one finger around without holding a key | The white dot follows your finger and a mint outline marks the zone. Nothing runs |
| G2 ★ | Make a gesture on each button you’ve assigned | The cue names the right button every time. Nothing opens |
| G3 ★ | Slide up and down both edges, starting once from each corner | The corners belong to the edges. The volume and brightness don’t change |
| G4 ★ | Draw a circle, a check mark and one of your own symbols | Each one is recognized |
| G5 | Draw the same symbols tilted a little to each side | They’re still recognized |
| G6 | Draw a scribble | “No match”, and nothing runs |

### In Live

| # | Do this | You should see |
| --- | --- | --- |
| G7 ★ | Click **Go Live**, then repeat a button and a symbol that open an app | The app opens once |
| G8 ★ | Slide up and down each edge | The volume and brightness follow your finger and stay where you lift it |
| G9 ★ | Slide the volume and press any other key before you lift your finger | The volume returns to where it started |
| G10 ★ | Press right ⌘–Tab, right ⌘–C and right ⌘–V | They do their normal job. No gesture cue appears |
| G11 | Mute the Mac, slide the volume up, then press another key before you lift | The Mac is muted again |
| G12 | Slide sideways across an edge | The level doesn’t change |
| G13 | Rest a finger on the trackpad before you hold right ⌘ | Foldbar asks you to lift your finger first. Nothing runs |
| G14 | Start a gesture, then add a second finger | The gesture is cancelled |
| G15 | Use Top 1 (**Select area**), drag a rectangle | A screenshot is taken. macOS may ask for Screen Recording permission the first time |
| G16 | Use Top 1 again and press **Esc** | No screenshot is taken |

### Editing, profiles and the pad

| # | Do this | You should see |
| --- | --- | --- |
| G17 ★ | Change a button in Trackpad Map and press **⌘Z**, then **⇧⌘Z** | The old assignment returns, then the new one |
| G18 | Add a symbol of your own, assign it, then delete it and press **⌘Z** | The symbol comes back with its assignment |
| G19 | Add an application profile with a different circle. Draw a circle in that app, then in another | Each app runs its own version |
| G20 | Press **Control–Option–G** and use the pad with a mouse | Buttons, edges and drawing all work. **Esc** closes it |
| G21 | In the pad, choose a symbol from the **Symbols** menu | It runs without drawing |
| G22 | Draw in **Symbol library & test…** while in Live | It names the symbol and never runs the action |
| G23 | Set an edge to **Page scroll** without Accessibility access | Foldbar says it needs access. Everything else still works |
| G24 | Set **At launch** to Practice while in Live, then reopen Foldbar | It starts in Practice. Until then it stays in Live |

## System Stats (S)

| # | Do this | You should see |
| --- | --- | --- |
| S1 ★ | Click the numbers beside the arrow | The whole dashboard opens below the menu bar, with 12 readings. Any it can’t read show a dash, never a made-up zero |
| S2 ★ | Compare CPU, memory and battery with Activity Monitor and the battery menu | They’re close. CPU won’t match exactly |
| S3 ★ | With the Mac plugged in, set the refresh to 1 second and watch CPU for a minute | It never flickers to a dash |
| S4 | Pin **Download** and download a large file | The speed rises, then drops when it finishes |
| S5 | Try to pin a fifth reading, then to unpin the last one | You can’t have more than four or fewer than one |
| S6 | Choose a preset, then click **Undo** within 20 seconds | Your own layout comes back |
| S7 | Turn off **Show in menu bar** | Only the arrow remains |
| S8 | Open an app with many menus on a small display | The readings shrink or give way to the arrow alone, and return when there’s room |
| S9 | In **Colors…**, change a color and click **Cancel** | Nothing changes |

### Alerts

An older event or a running Keep Awake session also lights the dot, so click **Activity → Clear list** first. Open **Colors…**, set the CPU Warning limit to 1 and click **Apply**. Then open **Alerts…**, set CPU to **Warning**, sustained for 10 seconds, with a 1-minute cooldown.

| # | Do this | You should see |
| --- | --- | --- |
| S10 ★ | Wait up to 30 seconds | One CPU entry in Activity and a dot on the arrow |
| S11 | Leave it for three minutes | No second alert, because CPU hasn’t recovered |
| S12 | In **Colors…**, switch CPU to **Monochrome** and apply | No repeat alert |
| S13 | Turn the CPU alert off. Choose **Snooze stat alerts → 15 minutes**, turn the alert on again and wait 30 seconds | No new alert. The arrow’s menu shows when the snooze ends |
| S14 | While snoozed, click **Activity → Test dot** | The dot still appears |

Set the CPU Warning limit back to 70 and turn the alert off when you’re done.

## Keep Awake (K)

| # | Do this | You should see |
| --- | --- | --- |
| K1 ★ | Set the reminder to 30 seconds with a banner. Start a 1-minute session | About 30 seconds later, a banner near the top right and an entry in Activity |
| K2 ★ | Repeat K1 and rest the pointer on the banner for 20 seconds | It stays until you move away, then closes |
| K3 ★ | Repeat K1 and click **Add 15 min** | The end time moves 15 minutes later |
| K4 | Repeat K1, ignore the banner, then use **Add 15 minutes** in Activity before the minute is up | The end time moves 15 minutes later |
| K5 | Let a 1-minute session run out | The session ends by itself and Activity shows an entry |
| K6 | Set your display to turn off after 1 minute. Run a 5-minute session with **Keep the display awake too** on, then off | On: the display stays lit. Off: it goes dark while the Mac keeps working |
| K7 | During a session, click **Quit Foldbar** in Settings | It asks first. **Cancel** keeps the session running |
| K8 | With no session running, enter 0, then 10081, as a custom duration | **Start timer** stays off and it asks for 1 to 10,080 minutes |

## Activity (A)

Use **Connect & test…** to copy the command with the right path. These examples assume Foldbar is in Applications.

Click **Clear list** before each one. With an empty list, the dot is blue in Practice, green during a Keep Awake session, and otherwise off.

| # | Do this | You should see |
| --- | --- | --- |
| A1 ★ | Click **Test dot**, then dismiss the entry with **×** | An orange dot, then the dot you had before, if any |
| A2 ★ | Run `"/Applications/Foldbar.app/Contents/Resources/after-job" sleep 5` in Terminal | After five seconds, an orange dot and “Terminal job finished” |
| A3 ★ | Run the same command with `false` instead of `sleep 5` | A red dot with a different shape, and a failed job in the list |
| A4 | Run it with `sleep 60` and press **Control–C** | The job stops at once and shows as failed |
| A5 | Turn off **Terminal & Shortcuts** and repeat A2 | No new entry, and the dot doesn’t change |
| A6 | Add the Shortcuts command to a shortcut and run it | “Shortcut finished” |
| A7 | Quit Foldbar and open it again | The list is empty |

## Sleep and wake (W)

| # | Do this | You should see |
| --- | --- | --- |
| W1 ★ | Hide your icons, put the Mac to sleep for a minute, then wake it | The icons are still hidden and the arrow works |
| W2 ★ | After waking, make a gesture and open the dashboard | Both work within a few seconds |
| W3 | Start a 5-minute session, sleep for 2 minutes, then wake | The end time hasn’t moved |
| W4 | Turn on **End the session when the Mac goes to sleep** and repeat W3 | The session has ended |
| W5 | Start a 1-minute session with a 30-second reminder. Sleep for 2 minutes, then wake | The session has ended, with no late reminder |

## Backups (B)

| # | Do this | You should see |
| --- | --- | --- |
| B1 ★ | Export, change a gesture and a color, then restore the file | The preview lists both changes. Afterwards, both are back as they were |
| B2 ★ | Choose **Preview previous settings** and restore | The restore from B1 is undone |
| B3 | Name a symbol “👨‍💻”, then export | The export works |
| B4 | Assign an app you don’t need to a button, export, then delete that app for good, then restore | The preview names the missing app. Everything else is restored |
| B5 | Try to restore a JSON file that isn’t from Foldbar | An error message, and nothing changes |

## Updates (U)

| # | Do this | You should see |
| --- | --- | --- |
| U1 ★ | Right-click the arrow and choose **Check for Updates…** | An answer within a few seconds. Before 2.9.1 is released, it’s “You’re ahead of the public release” |
| U2 | Turn off Wi-Fi and check again | “Couldn’t check for updates”, with a connection message. It works again once you’re online |
| U3 | Look at **Check automatically every day** on a new install | It’s off |

## Accessibility and appearance (V)

Turn VoiceOver on or off with **⌘F5**. VO means **Control–Option**.

| # | Do this | You should see |
| --- | --- | --- |
| V1 ★ | With VoiceOver on, press **VO–M** twice and move to the arrow | It says Foldbar, and whether it will show or hide icons |
| V2 ★ | On the arrow, press **VO–Command–Space** | Actions for the Foldbar menu, the dashboard and Settings, and each one works |
| V3 ★ | Go through each Settings page with VoiceOver | Every control has a name that makes sense |
| V4 | Use Settings with only the keyboard. Try **⌘Z**, **⌘W** and **⌘Q** | Undo, close and quit work |
| V5 | Look at every page in light mode and in dark mode | All text is easy to read |
| V6 | Make the Settings window as small as it goes, then large | Nothing is cut off. Long pages scroll |

## When you finish

1. Restore your `Before testing` file.
2. Set your gesture mode, reminder, menu bar and display sleep settings back to how you like them.
3. Turn on **Open at login** if you want it.

## Don’t test these yet

- **macOS 27.** It isn’t supported. Try it only on a separate install.
- **Opening the app without Open Anyway.** That needs Apple notarization, which Foldbar doesn’t have yet.

## Still to decide

- **Quit** in the arrow’s menu, or **⌘Q**, ends a Keep Awake session without asking, while **Quit Foldbar** in Settings asks first. Should both ask?
