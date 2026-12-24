# Foldbar contributor guide for coding agents

Foldbar is a macOS 26 menu bar app written in Swift 6. It combines a foldable icon group, a trackpad editor, live system readings, local activity events and timed sleep prevention. See [the tour](docs/TOUR.md) for screen names and [the guide](docs/GUIDE.md) for observable behavior.

## Build and verify

- Use an Apple silicon Mac with Swift 6.2 and the macOS 26 SDK. Scripts run in zsh. There is no Swift package, Xcode project or dependency installation step.
- Run `./test.sh` from the repository root. The script runs three groups in parallel and returns a nonzero status if any group fails. It reads live sensors and briefly exercises Keep Awake. The integration executable uses `-D FOLDBAR_TESTS`, isolated defaults and its own message channel.
- Run `./build.sh` for a signed local bundle in `build/Foldbar.app`. Pass an absolute output directory to isolate another build. It signs ad hoc with the hardened runtime unless `FOLDBAR_SIGN_IDENTITY` names a certificate. Keep ad hoc builds byte for byte reproducible.
- Run `python3 scripts/check-docs.py` and `git diff --check`. Report the exact checks run, hardware used and remaining gaps. On non-macOS hosts, report that native verification is pending.
- New Swift files under [Sources/Foldbar](Sources/Foldbar) are automatically included by [sources.sh](scripts/sources.sh). Register new standalone test programs and dependencies in [scripts/test.sh](scripts/test.sh). Keep standalone test entry points out of the release build.

## Code map

[Architecture and test map](docs/ARCHITECTURE.md) links to each feature, entry point and matching test suite. Start in [App](Sources/Foldbar/App) for lifecycle or status item changes. Keep system integrations in [Platform](Sources/Foldbar/Platform), shipped files in [Resources](Resources), test programs in [Tests](Tests) and release tools in [packaging](packaging). Follow the [release checklist](docs/RELEASING.md) and record user-visible changes in [CHANGELOG.md](CHANGELOG.md).

## Behavior to preserve

1. Keep observable UI state on the main actor. Avoid blocking the menu bar while sampling. Handle unavailable hardware and missing samples explicitly.
2. Practice prevents gesture side effects. Manual timer controls still work. Startup mode and current mode are independent. The symbol test canvas never executes actions.
3. Route a gesture by its starting zone. Both edge strips own their corners. The preview follows the current contact independently. Do not store raw touch streams.
4. A color change alone creates no event. A sustained rule needs confirming samples. Snooze affects only new stat events. An existing incident needs recovery and cooldown to fire again.
5. Keep CLI signals limited to accepted event types. Never include command text or output in Activity. Preserve the job exit code and report interrupted jobs. Keep the bundle identifier, CLI receiver and distributed channel consistent.
6. Preserve Codable raw values, backup validation and migration. Verify old settings still load. Exclude local paths, permissions, events and active sessions from exported data.
7. Keep tests and demos separate from installed preferences. Don’t change login registration, system permissions or someone’s live settings for a test. Use synthetic data for images and fixtures.
8. Manual update checks contact the public GitHub release endpoint by repository number, which survives a rename. Never follow redirects. Keep scheduled checks opt-in, downloads user-controlled and release links restricted to this repository. Use injected responses in tests.

## Typical changes

**New action.** Add an `Intent` with a stable raw value, title and icon. Review `Destination` labels, the assignment menu, `Engine.launch` and `Engine.perform`. Cover Practice, missing destinations, restore behavior and the Live route.

**New reading.** Follow `Metric` through acquisition, unit formatting, charts, bar width, unavailable states, thresholds, alert direction and settings restore. Check sizing in both the card grid and the dashboard. Update tests that assume twelve readings.

**Before handing off.** Add a focused regression test, run the commands above and update the user guide when behavior changes. Review screenshots for names, app paths, activity and personal stats. Never commit generated builds or preferences.
