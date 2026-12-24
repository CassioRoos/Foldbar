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
        // Names may hold an emoji joiner or a direction mark. The app saves both.
        edited.layout.symbols.append(SymbolModel(id:UUID().uuidString,name:"👨\u{200D}💻",points:points.reversed(),target:Destination(action:.notes)))
        edited.profiles.add(AppProfile(bundleID:"com.example.mark",name:"\u{200E}Chat",layout:.initial()))
        edited.colors[.cpu].warning=42
        edited.alerts[.battery].trigger = .critical
        edited.reminder?.leadSeconds=330
        edited.reminder?.banner=false
        edited.snooze?.customMinutes=72
        edited.snooze?.morningHour=6
        edited.snooze?.morningMinute=30
        let data=try edited.export(resolve:resolve).data
        let json=String(decoding:data,as:UTF8.self)
        for privateKey in ["Private Folder","deadline","notices","history","practice\"","login","upgradeAwake","foregroundID","snoozeUntil","snoozeState","reminderDue","reminderSent","delivered","suppressed"] {
            precondition(!json.contains(privateKey))
        }
        let decoded=try FoldbarBackup.decode(data,resolve:resolve).settings
        precondition(decoded.schemaVersion==2 && decoded==edited && decoded.changes(from:edited).isEmpty)
        for name in ["Tab\u{7}","Swap\u{202E}txt","Hide\u{2066}x"] {
            var unsafe=original
            unsafe.profiles.add(AppProfile(bundleID:"com.example.unsafe",name:name,layout:.initial()))
            precondition((try? unsafe.export(resolve:resolve))==nil,"unsafe name")
        }
        let lines=decoded.changes(from:original).joined(separator:" ")
        for term in ["Top 4","Angle","Add profile","Work","Left edge","75 minutes","CPU","Stat alerts","Keep Awake reminder","5 min 30 sec","Reminder banner","Custom snooze","06:30"] {precondition(lines.contains(term),term)}
        precondition(original.changes(from:decoded).joined().contains("Remove profile"))
        try original.saveRecovery(to:recovery)
        let undo=try FoldbarBackup.decode(FoldbarBackup.contents(recovery),resolve:resolve).settings
        precondition(undo==original)
        try edited.saveRecovery(to:recovery)
        let undoAgain=try FoldbarBackup.decode(FoldbarBackup.contents(recovery),resolve:resolve).settings
        precondition(undoAgain==edited)
        // Reproduce the exact schema emitted by 2.8. Restoring it must never infer
        // new session or preference values from the fields it lacks.
        var legacy=original
        legacy.schemaVersion=1
        legacy.snooze=nil
        legacy.reminder=nil
        let legacyData=try JSONEncoder().encode(legacy)
        let upgraded=try FoldbarBackup.decode(legacyData,preserving:edited,resolve:resolve).settings
        var expected=original
        expected.reminder=edited.reminder
        expected.snooze=edited.snooze
        precondition(upgraded==expected)
        let preservedChanges=upgraded.changes(from:edited).joined()
        precondition(!preservedChanges.contains("snooze") && !preservedChanges.contains("reminder"))
        let upgradedData=try upgraded.export(resolve:resolve).data
        let upgradedAgain=try FoldbarBackup.decode(upgradedData,resolve:resolve).settings
        precondition(upgradedAgain==expected)
        if CommandLine.arguments.count==2 {
            let oldURL=URL(fileURLWithPath:CommandLine.arguments[1])
            let input=try Data(contentsOf:oldURL)
            let raw=try JSONDecoder().decode(FoldbarBackup.self,from:input)
            precondition(raw.schemaVersion==1 && raw.reminder==nil && raw.snooze==nil)
            let actual=try FoldbarBackup.decode(FoldbarBackup.contents(oldURL),preserving:edited,resolve:resolve).settings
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
        func reject(_ raw:Data) {
            do {_=try FoldbarBackup.decode(raw,resolve:resolve);preconditionFailure("Invalid backup accepted")}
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
        let big=folder.appendingPathComponent("Big.json")
        try Data(repeating:32,count:8*1024*1024+1).write(to:big)
        do {_=try FoldbarBackup.contents(big);preconditionFailure("Oversize file read")} catch {rejected+=1}
        try missingApps(original,recovery)
        try fixtures(edited)
        print("Passed 2.8 migration, 2.9 backup round trips, assignment previews, privacy checks, recovery swap and \(rejected) rejection cases")
    }
    private static func missingApps(_ original:FoldbarBackup,_ recovery:URL) throws {
        let notion=Destination(app:"/Applications/Notion.app",bundleID:"com.example.notion")
        let bare=Destination(app:"/Applications/Bare.app")
        var edited=original
        edited.layout.buttons[6]=notion
        edited.layout.buttons[7]=bare
        edited.layout.symbols[0].target=notion
        edited.profiles.add(AppProfile(bundleID:"com.example.work",name:"Work",layout:edited.layout))
        // A moved app is found by ID. A missing one is named and still exported.
        let moved=try edited.export(resolve:{_ in "/Elsewhere/Notion.app"})
        precondition(moved.missing.count==2 && moved.missing.allSatisfy{$0.contains("Bare") && $0.contains("left out")})
        let gone=try edited.export(resolve:{_ in nil})
        precondition(gone.data==moved.data && gone.missing.contains("Default · Bottom 3 · Notion"))
        precondition(gone.missing.contains("Work · Bottom 3 · Notion") && gone.missing.count==6)
        let text=String(decoding:gone.data,as:UTF8.self)
        precondition(!text.contains("Applications") && !text.contains("Bare") && text.contains("com.example.notion"))
        let elsewhere=try FoldbarBackup.decode(gone.data,resolve:{_ in "/Elsewhere/Notion.app"})
        precondition(elsewhere.missing.isEmpty && elsewhere.settings.layout.buttons[6].app=="/Elsewhere/Notion.app")
        // Without the app the rest of the file still imports.
        var asked=[String]()
        let bareMac=try FoldbarBackup.decode(gone.data,resolve:{asked.append($0);return nil})
        precondition(bareMac.missing.contains("Default · Bottom 3 · com.example.notion") && bareMac.missing.count==4)
        precondition(bareMac.settings.layout.buttons[6]==Destination() && bareMac.settings.profiles.find("com.example.work") != nil)
        precondition(Set(asked)==["com.example.notion"])
        // Recovery needs no installed app and brings every assignment back unchanged.
        try edited.saveRecovery(to:recovery)
        let file=try FoldbarBackup.contents(recovery)
        precondition(!String(decoding:file,as:UTF8.self).contains("Applications"))
        let kept=try JSONDecoder().decode(FoldbarBackup.Assignments.self,from:JSONEncoder().encode(edited.assignments))
        let back=try FoldbarBackup.decode(file,recovering:kept,resolve:{_ in nil})
        precondition(back.settings==edited && back.missing.isEmpty)
        // A changed ID in the file never picks up the kept path.
        let swapped=Data(String(decoding:file,as:UTF8.self).replacingOccurrences(of:"com.example.notion",with:"com.example.other").utf8)
        let other=try FoldbarBackup.decode(swapped,recovering:kept,resolve:{_ in nil})
        precondition(other.settings.layout.buttons[6]==Destination() && other.missing.count==4)
        print("Passed missing, moved and unidentified apps in export, import and recovery")
    }
    // Synthetic settings written by the 2.9.0 encoder. The 2.8 file has the schema 1 fields.
    private static func fixtures(_ current:FoldbarBackup) throws {
        let folder=URL(fileURLWithPath:"Tests/Backups/Fixtures",isDirectory:true)
        for (name,schema) in [("Foldbar 2.8.json",1),("Foldbar 2.9.json",2)] {
            let file=try FoldbarBackup.contents(folder.appendingPathComponent(name))
            let raw=try JSONDecoder().decode(FoldbarBackup.self,from:file)
            precondition(raw.schemaVersion==schema && (raw.reminder==nil)==(schema==1) && (raw.snooze==nil)==(schema==1))
            let (settings,missing)=try FoldbarBackup.decode(file,preserving:current,resolve:{$0=="com.example.notes" ? "/Test/Notes.app":nil})
            precondition(missing.isEmpty && settings.layout.buttons[6].app=="/Test/Notes.app" && settings.layout.buttons[1].action == .playback)
            precondition(settings.layout.symbols.last?.name=="Angle" && settings.profiles.find("com.example.editor") != nil)
            precondition(settings.options.pins==[.cpu,.gpu,.ram,.pressure] && settings.options.bits && settings.delay==5)
            precondition(settings.colors[.cpu].warning==60 && settings.alerts[.disk].cooldown==900 && settings.defaultMinutes==45)
            precondition(settings.reminder==(schema==1 ? current.reminder:ReminderSettings(leadSeconds:300,banner:true)))
            precondition(settings.snooze?.customMinutes==(schema==1 ? current.snooze?.customMinutes:90))
            let absent=try FoldbarBackup.decode(file,preserving:current,resolve:{_ in nil})
            precondition(absent.missing.count==4 && absent.missing.contains("Editor · Angle · com.example.notes"))
        }
        // Imports stay strict. Only local preferences fill in missing fields.
        let file=try FoldbarBackup.contents(folder.appendingPathComponent("Foldbar 2.9.json"))
        var object=try JSONSerialization.jsonObject(with:file) as! [String:Any]
        var options=object["options"] as! [String:Any]
        options["bits"]=nil
        object["options"]=options
        let damaged=try JSONSerialization.data(withJSONObject:object)
        do {_=try FoldbarBackup.decode(damaged,resolve:{_ in nil});preconditionFailure("Damaged file accepted")} catch {}
        print("Passed the committed 2.8 and 2.9 files")
    }
}
