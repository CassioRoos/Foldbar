# Foldbar contributor guide for coding agents

Foldbar is a macOS 26 menu bar app written in Swift 6. It combines a foldable icon group, a trackpad editor, live system readings, local activity events and timed sleep prevention. See [the tour](docs/TOUR.md) for screen names and [the guide](docs/GUIDE.md) for observable behavior.

## Build and verify

- Use an Apple silicon Mac with Swift 6.2 and the macOS 26 SDK. Scripts run in zsh. There is no Swift package, Xcode project or dependency installation step.
- Run `./test.sh` from the repository root. The script runs three groups in parallel and returns a nonzero status if any group fails. It reads live sensors and briefly exercises Keep Awake. The integration executable uses `-D FOLDBAR_TESTS`, isolated defaults and its own message channel.
- Run `./build.sh` for a signed local bundle in `build/Foldbar.app`. Pass an absolute output directory to isolate another build. This uses ad hoc signing only.
- Run `git diff --check`. Report the exact checks run, hardware used and remaining gaps. On non-macOS hosts, report that native verification is pending.
- New app files belong in `appSources` in [sources.sh](sources.sh). Update the relevant standalone compilation lists in [test.sh](test.sh) too. Keep standalone test entry points out of the release build.

## Code map

| Change | Start here | Verification |
| --- | --- | --- |
| Status item, clicks, login, settings navigation | main.swift (`Foldbar`), Settings.swift, BarFit.swift | MonitorTests.swift, ActivityTests.swift, manual menu clicks |
| Global keys, app launches, area capture | Controls.swift (`Engine`, `Keys`), Actions.swift (`Intent`), Devices.swift | ActivityTests.swift, manual cancellation |
| Touch input and on-screen pad | TouchSource.swift, GesturePad.swift (`Tracker`), LiveMap.swift, Board.swift | LayoutTests.swift, manual Practice preview |
| Assignments, zones, symbols | Layout.swift, TrackpadMap.swift, Shapes.swift, SymbolLibrary.swift | LayoutTests.swift, Tests.swift |
| App profiles and conflicts | Profiles.swift, ProfilePicker.swift, SetupChecks.swift, ChecksView.swift | ProfileTests.swift, ActivityTests.swift |
| Sampling, formatting, history | Sensors.swift (`Metric`, `Reading`), Monitor.swift, MonitorUI.swift | MonitorTests.swift |
| Colors, sustained alerts, snooze | BarColors.swift, InkEditor.swift, StatAlerts.swift, Snooze.swift | MonitorTests.swift, ActivityTests.swift |
| Keep Awake and reminders | Controls.swift, AwakeTime.swift, Reminder.swift, ReminderBanner.swift | ReminderTests.swift, ActivityTests.swift |
| Event delivery and badge | after-job, main.swift (`--signal`), ActivityTypes.swift, Controls.swift, Activity.swift | ActivityTests.swift |
| Export, validation and recovery | Backup.swift, BackupUI.swift | BackupTests.swift, ActivityTests.swift |

## Behavior to preserve

1. Keep observable UI state on the main actor. Avoid blocking the menu bar while sampling. Handle unavailable hardware and missing samples explicitly.
2. Practice prevents gesture side effects. Manual timer controls still work. Startup mode and current mode are independent. The symbol test canvas never executes actions.
3. Route a gesture by its starting zone. Both edge strips own their corners. The preview follows the current contact independently. Do not store raw touch streams.
4. A color change alone creates no event. A sustained rule needs confirming samples. Snooze affects only new stat events. An existing incident needs recovery and cooldown to fire again.
5. Keep CLI signals limited to accepted event types. Never include command text or output in Activity. Preserve the job exit code. Keep the bundle identifier, CLI receiver and distributed channel consistent.
6. Preserve Codable raw values, backup validation and migration. Verify old settings still load. Exclude local paths, permissions, events and active sessions from exported data.
7. Keep tests and demos separate from installed preferences. Don’t change login registration, system permissions or someone’s live settings for a test. Use synthetic data for images and fixtures.

## Typical changes

**New action.** Add an `Intent` with a stable raw value, title and icon. Review `Destination` labels, the assignment menu, `Engine.launch` and `Engine.perform`. Cover Practice, missing destinations, restore behavior and the Live route.

**New reading.** Follow `Metric` through acquisition, unit formatting, charts, bar width, unavailable states, thresholds, alert direction and settings restore. Check sizing in both the card grid and the dashboard. Update tests that assume twelve readings.

**Before handing off.** Add a focused regression test, run the commands above and update the user guide when behavior changes. Review screenshots for names, app paths, activity and personal stats. Never commit generated builds or preferences.
