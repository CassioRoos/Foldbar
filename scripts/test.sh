#!/bin/zsh
set -eu
cd "${0:A:h}/.."
source scripts/sources.sh
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT

# Small test programs compile only the files they exercise.
gestures="$sourceRoot/Gestures"
stats="$sourceRoot/SystemStats"
awake="$sourceRoot/KeepAwake/AwakeTime.swift"
layoutSources=("$gestures"/{Layout,Shapes}.swift "$sourceRoot"/Platform/{TouchSource,Devices}.swift "$sourceRoot/App/Actions.swift")
monitorSources=("$stats"/{Sensors,Monitor,BarColors,StatAlerts,BarFit,Snooze}.swift)

function runFoldbarTests() {
    local name="$1"
    shift
    swiftc -swift-version 6 -whole-module-optimization "$@" -o "$tmp/$name" && "$tmp/$name"
}

(
    runFoldbarTests updates "$sourceRoot"/Updates/{Release,UpdateChecker}.swift Tests/Updates/UpdateTests.swift &&
    runFoldbarTests reminders "$awake" Tests/KeepAwake/ReminderTests.swift &&
    runFoldbarTests shapes "$gestures/Shapes.swift" Tests/Gestures/ShapeTests.swift &&
    runFoldbarTests layout Tests/Gestures/LayoutTests.swift "$awake" "$layoutSources[@]" &&
    runFoldbarTests profiles Tests/Gestures/ProfileTests.swift "$gestures/Profiles.swift" "$layoutSources[@]"
) > "$tmp/layout.log" 2>&1 & a=$!
(
    runFoldbarTests monitor Tests/SystemStats/MonitorTests.swift "$stats"/{MonitorUI,InkEditor}.swift "$monitorSources[@]" &&
    runFoldbarTests backups Tests/Backups/BackupTests.swift "$sourceRoot/Backups/Backup.swift" \
        "$sourceRoot/Activity/ActivityTypes.swift" "$gestures/Profiles.swift" "$awake" "$layoutSources[@]" "$monitorSources[@]"
) > "$tmp/monitor.log" 2>&1 & b=$!
# A unique executable and event channel isolate preferences and messages from the installed app.
runFoldbarTests "FoldbarTests-$$" -D FOLDBAR_TESTS "$appSources[@]" Tests/Integration/ActivityTests.swift > "$tmp/app.log" 2>&1 & c=$!
failed=0
for job in $a $b $c; do wait "$job" || failed=1; done
cat "$tmp/layout.log" "$tmp/monitor.log" "$tmp/app.log"
exit $failed
