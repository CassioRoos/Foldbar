#!/bin/zsh
set -eu
cd "${0:A:h}"
source ./sources.sh
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT
base=(Layout.swift Shapes.swift TouchSource.swift Devices.swift Actions.swift)
stats=(Sensors.swift Monitor.swift BarColors.swift StatAlerts.swift BarFit.swift Snooze.swift)
function runFoldbarTests() {
    local name="$1"
    shift
    swiftc -swift-version 6 -whole-module-optimization "$@" -o "$tmp/$name" && "$tmp/$name"
}
(
    runFoldbarTests reminders AwakeTime.swift ReminderTests.swift &&
    runFoldbarTests shapes Shapes.swift Tests.swift &&
    runFoldbarTests layout LayoutTests.swift AwakeTime.swift "$base[@]" &&
    runFoldbarTests profiles ProfileTests.swift Profiles.swift "$base[@]"
) > "$tmp/layout.log" 2>&1 & a=$!
(
    runFoldbarTests monitor MonitorTests.swift MonitorUI.swift InkEditor.swift "$stats[@]" &&
    runFoldbarTests backups BackupTests.swift Backup.swift ActivityTypes.swift Profiles.swift AwakeTime.swift "$base[@]" "$stats[@]"
) > "$tmp/monitor.log" 2>&1 & b=$!
# A unique executable and event channel isolate preferences and messages from the installed app.
runFoldbarTests "FoldbarTests-$$" -D FOLDBAR_TESTS "$appSources[@]" ActivityTests.swift > "$tmp/app.log" 2>&1 & c=$!
failed=0
for job in $a $b $c; do wait "$job" || failed=1; done
cat "$tmp/layout.log" "$tmp/monitor.log" "$tmp/app.log"
exit $failed
