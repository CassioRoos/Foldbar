import Foundation

@main enum BackupTests {
    static func main() throws {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        defer {try? FileManager.default.removeItem(at:folder)}
        let recovery=folder.appendingPathComponent("Before Restore.json")
        let original=FoldbarBackup(layout:.initial(),profiles:GestureProfiles(),options:BarOptions(),colors:InkSettings(),
                                   alerts:StatAlertSettings(),barKey:BindingKey.b.rawValue,padKey:BindingKey.g.rawValue,
                                   delay:0,hover:true,hold:true,practiceAtLaunch:false,jobs:true,endings:true,
                                   defaultMinutes:30,startAwake:false,endOnSleep:false,keepDisplay:true)
        let path="/Private Folder/Test.app"
        let resolve:FoldbarBackup.Resolve={$0=="com.example.test" ? path:nil}
        var edited=original
        edited.layout.buttons[3]=Destination(app:path,bundleID:"com.example.test")
        let points=Strokes.sample([CGPoint.zero,CGPoint(x:200,y:0),CGPoint(x:200,y:100)]).map{CGPoint(x:100*$0.x,y:100*$0.y)}
        edited.layout.symbols.append(SymbolModel(id:UUID().uuidString,name:"Angle",points:points,target:Destination(action:.notes)))
        edited.layout.left.kind = .brightness
        edited.hold=false
        edited.defaultMinutes=75
        edited.profiles.add(AppProfile(bundleID:"com.example.work",name:"Work",layout:edited.layout))
        edited.colors[.cpu].warning=42
        edited.alerts[.battery].trigger = .critical
        edited.reminder?.leadSeconds=330
        edited.reminder?.banner=false
        edited.snooze?.customMinutes=72
        edited.snooze?.morningHour=6
        edited.snooze?.morningMinute=30
        let data=try edited.data(resolve:resolve)
        let json=String(decoding:data,as:UTF8.self)
        for privateKey in ["Private Folder","deadline","notices","history","practice\"","login","upgradeAwake","foregroundID","snoozeUntil","snoozeState","reminderDue","reminderSent","delivered","suppressed"] {
            precondition(!json.contains(privateKey))
        }
        let decoded=try FoldbarBackup.decode(data,resolve:resolve)
        precondition(decoded.schemaVersion==2 && decoded==edited && decoded.changes(from:edited).isEmpty)
        let lines=decoded.changes(from:original).joined(separator:" ")
        for term in ["Top 4","Angle","Add profile","Work","Left edge","75 minutes","CPU","Stat alerts","Keep Awake reminder","5 min 30 sec","Reminder banner","Custom snooze","06:30"] {precondition(lines.contains(term),term)}
        precondition(original.changes(from:decoded).joined().contains("Remove profile"))
        try original.saveRecovery(to:recovery,resolve:resolve)
        let undo=try FoldbarBackup.read(recovery,resolve:resolve)
        precondition(undo==original)
        try edited.saveRecovery(to:recovery,resolve:resolve)
        let undoAgain=try FoldbarBackup.read(recovery,resolve:resolve)
        precondition(undoAgain==edited)
        // Reproduce the exact schema emitted by 2.8. Restoring it must never infer
        // new session or preference values from the fields it lacks.
        var legacy=original
        legacy.schemaVersion=1
        legacy.snooze=nil
        legacy.reminder=nil
        let legacyData=try JSONEncoder().encode(legacy)
        let upgraded=try FoldbarBackup.decode(legacyData,preserving:edited,resolve:resolve)
        var expected=original
        expected.reminder=edited.reminder
        expected.snooze=edited.snooze
        precondition(upgraded==expected)
        let preservedChanges=upgraded.changes(from:edited).joined()
        precondition(!preservedChanges.contains("snooze") && !preservedChanges.contains("reminder"))
        let upgradedData=try upgraded.data(resolve:resolve)
        let upgradedAgain=try FoldbarBackup.decode(upgradedData,resolve:resolve)
        precondition(upgradedAgain==expected)
        if CommandLine.arguments.count==2 {
            let oldURL=URL(fileURLWithPath:CommandLine.arguments[1])
            let input=try Data(contentsOf:oldURL)
            let raw=try JSONDecoder().decode(FoldbarBackup.self,from:input)
            precondition(raw.schemaVersion==1 && raw.reminder==nil && raw.snooze==nil)
            let actual=try FoldbarBackup.read(oldURL,preserving:edited,resolve:resolve)
            var migrated=raw
            migrated.schemaVersion=2
            migrated.reminder=edited.reminder
            migrated.snooze=edited.snooze
            precondition(actual==migrated)
            let after=try Data(contentsOf:oldURL)
            precondition(input==after)
            print("Verified the 2.8 settings file read-only with 2.9-only preferences preserved")
        }
        var rejected=0
        func reject(_ raw:Data, resolver:FoldbarBackup.Resolve=resolve) {
            do {_=try FoldbarBackup.decode(raw,resolve:resolver);preconditionFailure("Invalid backup accepted")}
            catch {rejected+=1}
        }
        func invalid(_ edit:(inout FoldbarBackup)->Void) throws {
            var bad=original
            edit(&bad)
            reject(try JSONEncoder().encode(bad))
        }
        reject(Data("not json".utf8))
        reject(Data("{}".utf8))
        reject(Data(repeating:0,count:8*1024*1024+1))
        reject(data,resolver:{_ in nil})
        reject(try JSONEncoder().encode(edited)) // raw paths are never accepted
        try invalid{$0.schemaVersion=3}
        try invalid{$0.schemaVersion=0}
        try invalid{$0.schemaVersion=1}
        try invalid{$0.reminder=nil}
        try invalid{$0.snooze=nil}
        try invalid{$0.reminder?.leadSeconds = -1}
        try invalid{$0.reminder?.leadSeconds = ReminderSettings.maximum+1}
        try invalid{$0.snooze?.customMinutes=0}
        try invalid{$0.snooze?.customMinutes=10081}
        try invalid{$0.snooze?.morningHour=24}
        try invalid{$0.snooze?.morningMinute=60}
        reject(legacyData) // No current settings supplied to preserve
        try invalid{$0.defaultMinutes=0}
        try invalid{$0.barKey=$0.padKey}
        try invalid{$0.padKey="custom unsupported shortcut"}
        try invalid{$0.layout.rail=1}
        try invalid{$0.layout.buttons=[]}
        try invalid{$0.layout.trigger="foo"}
        try invalid{$0.layout.symbols[0].points=[]}
        try invalid{$0.layout.buttons[2]=Destination(app:"smb://host/Test.app",bundleID:"com.example.test")}
        try invalid{$0.layout.buttons[0]=Destination(app:"installed-app",bundleID:"../../Test.app")}
        try invalid{$0.options.pins=[.cpu,.cpu]}
        try invalid{$0.colors[.gpu].critical=2}
        try invalid{$0.alerts[.cpu].duration=1}
        try invalid{$0.profiles.apps=[AppProfile(bundleID:"bad/id",name:"Broken",layout:.initial())]}
        do {try edited.saveRecovery(to:recovery,resolve:{_ in "/Other/Test.app"});preconditionFailure("Wrong app accepted")}
        catch {rejected+=1}
        let retained=try FoldbarBackup.read(recovery,resolve:resolve)
        precondition(retained==edited)
        print("Passed 2.8 migration, 2.9 backup round trips, assignment previews, privacy checks, recovery swap and \(rejected) rejection cases")
    }
}
