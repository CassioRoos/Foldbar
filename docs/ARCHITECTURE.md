# How Foldbar fits together

[Home](../README.md) · [First code change](../CONTRIBUTING.md) · [User guide](GUIDE.md) · [AI contributor notes](../AGENTS.md)

Start with the folder for the feature you’re changing. All app files compile into one Swift executable. The folders help you find related code without adding package dependencies or new build targets.

```text
Sources/Foldbar/
  App/           Launch, menu bar, settings window and action routing
  Activity/      Events, source switches and Terminal integration
  Backups/       File format, validation, preview and recovery
  Gestures/      Map, stroke matching, profiles and gesture pad
  KeepAwake/     Timer math, reminder editor and banner
  Platform/      Trackpad contacts, volume, brightness and scrolling
  Setup/         Shortcut, app and symbol checks
  SystemStats/   Readings, dashboard, colors, alerts and snooze
  Updates/       Stable releases, check schedule and update window
Tests/           Standalone test programs by feature and integration tests
Resources/       Info.plist and the after-job helper shipped in the app
scripts/         Compiler inputs, icon generator, tests and documentation checks
packaging/       Disk image creation and copy verification
docs/            Tour, user guide, code map and screenshots
.github/         macOS checks and issue and pull request templates
```

## Follow one click

The arrow and the readings share a single status item. [Foldbar.clicked](../Sources/Foldbar/App/main.swift) checks which part you clicked. A click on the arrow changes the divider width. A click on the numbers opens the [dashboard](../Sources/Foldbar/SystemStats/MonitorUI.swift). A right-click builds a menu from current state.

```mermaid
flowchart TD
    A[App / Foldbar] --> B[Settings and menu bar]
    A --> C[Engine]
    A --> D[Monitor]
    A --> E[UpdateChecker]
    F[Trackpad or Gesture Pad] --> G[Tracker and Layout]
    G --> C
    C --> H[Apps and device controls]
    C --> I[Keep Awake]
    I --> J[Activity]
    D -->|Sustained alerts| J
    J -->|Latest event| B
    D -->|Readings| B
    E -->|Available version| B
```

## Where would I make a change?

| Task | Follow the code | Test |
| --- | --- | --- |
| Change sidebar text | [SettingsView](../Sources/Foldbar/App/Settings.swift) | [First code change](../CONTRIBUTING.md) |
| Add a button action | [Intent](../Sources/Foldbar/App/Actions.swift) → [Board](../Sources/Foldbar/Gestures/Board.swift) → [Engine](../Sources/Foldbar/App/Controls.swift) | [Integration](../Tests/Integration/ActivityTests.swift) |
| Adjust zone boundaries | [TouchSource](../Sources/Foldbar/Platform/TouchSource.swift) → [Layout](../Sources/Foldbar/Gestures/Layout.swift) → [Tracker](../Sources/Foldbar/Gestures/GesturePad.swift) | [Layout](../Tests/Gestures/LayoutTests.swift) |
| Change symbol matching or routing | [Shapes](../Sources/Foldbar/Gestures/Shapes.swift) and [Profiles](../Sources/Foldbar/Gestures/Profiles.swift) | [Shapes](../Tests/Gestures/ShapeTests.swift) and [Profiles](../Tests/Gestures/ProfileTests.swift) |
| Diagnose a setup warning | [SetupChecks](../Sources/Foldbar/Setup/SetupChecks.swift) → [ChecksView](../Sources/Foldbar/Setup/ChecksView.swift) | [Integration](../Tests/Integration/ActivityTests.swift) |
| Add a sensor | [Sensors](../Sources/Foldbar/SystemStats/Sensors.swift) → [Monitor](../Sources/Foldbar/SystemStats/Monitor.swift) → [MonitorUI](../Sources/Foldbar/SystemStats/MonitorUI.swift) | [Monitor](../Tests/SystemStats/MonitorTests.swift) |
| Change an alert | [BarColors](../Sources/Foldbar/SystemStats/BarColors.swift) → [StatAlerts](../Sources/Foldbar/SystemStats/StatAlerts.swift) → [Snooze](../Sources/Foldbar/SystemStats/Snooze.swift) | [Monitor](../Tests/SystemStats/MonitorTests.swift) |
| Adjust timer behavior | [AwakeTime](../Sources/Foldbar/KeepAwake/AwakeTime.swift) → [Engine.tick](../Sources/Foldbar/App/Controls.swift) → [ReminderBanner](../Sources/Foldbar/KeepAwake/ReminderBanner.swift) | [Reminders](../Tests/KeepAwake/ReminderTests.swift) |
| Trace a job signal | [after-job](../Resources/after-job) → [signal types](../Sources/Foldbar/Activity/ActivityTypes.swift) → [Activity](../Sources/Foldbar/Activity/Activity.swift) | [Integration](../Tests/Integration/ActivityTests.swift) |
| Change exported settings | [Backup](../Sources/Foldbar/Backups/Backup.swift) → [BackupUI](../Sources/Foldbar/Backups/BackupUI.swift) | [Backups](../Tests/Backups/BackupTests.swift) |
| Update the release check | [Release](../Sources/Foldbar/Updates/Release.swift) → [UpdateChecker](../Sources/Foldbar/Updates/UpdateChecker.swift) → [UpdateView](../Sources/Foldbar/Updates/UpdateView.swift) | [Updates](../Tests/Updates/UpdateTests.swift) |

## What survives a restart?

Preferences and app assignments live in local defaults. Backup imports validate destinations before applying changes. Session state has different lifetimes. A snooze can survive a restart. Raw contacts, chart samples and activity entries stay in memory. Update settings, the latest checked tag and timestamps stay on the current Mac and are excluded from portable backups.

## What runs when I build?

[The source selector](../scripts/sources.sh) gathers Swift files under Sources/Foldbar. [The build script](../scripts/build.sh) builds the executable, adds the icon, helper and license, and verifies the signed bundle. [The test runner](../scripts/test.sh) compiles standalone units with their dependencies. Its integration build substitutes a test entry point for app launch.

[GitHub Actions](../.github/workflows/macos.yml) runs the documentation check, test suite and bundle verification on macOS. Test physical touch, brightness, scrolling, login and the installer on a Mac before release. The [packaging guide](../CONTRIBUTING.md#package-the-drag-to-applications-download) covers the DMG separately.
