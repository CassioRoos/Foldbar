import Foundation

struct BackupError:LocalizedError {
    let errorDescription:String?
    init(_ message:String) {errorDescription=message}
}

// Only durable, user-editable preferences belong here. Never archive UserDefaults wholesale.
struct FoldbarBackup:Codable,Equatable {
    static let currentSchema=2
    var schemaVersion=currentSchema
    var layout:Layout
    var profiles:GestureProfiles
    var options:BarOptions
    var colors:InkSettings
    var alerts:StatAlertSettings
    var barKey:String
    var padKey:String
    var delay:Int
    var hover:Bool
    var hold:Bool
    var practiceAtLaunch:Bool
    var jobs:Bool
    var endings:Bool
    var defaultMinutes:Int
    var startAwake:Bool
    var endOnSleep:Bool
    var keepDisplay:Bool
    // Both are required in version 2. Optional decoding lets us distinguish a genuine
    // 2.8 backup from a damaged 2.9 export without treating absent fields as defaults.
    var reminder:ReminderSettings? = ReminderSettings()
    var snooze:SnoozeSettings? = SnoozeSettings()

    // A resolver is injected so a file can only reference an installed app by ID.
    // No path from the file is passed to the filesystem or Launch Services.
    typealias Resolve = (String)->String?
    private static let marker="installed-app"
    private static let limit=8*1024*1024

    // Emoji and some app names contain invisible joiners and direction marks. Accept those.
    // Reject control characters and the marks that can reorder the text around a name.
    private static func clean(_ text:String)->Bool {
        !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        !text.unicodeScalars.contains { $0.properties.generalCategory == .control ||
            (0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value) }
    }
    private static func validID(_ id:String)->Bool {
        !id.isEmpty && id.utf8.count<=255 && id != "." && !id.contains("..") &&
        id.utf8.allSatisfy{ (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || [45,46,95].contains($0) }
    }
    private static func validLayout(_ l:Layout)->Bool {
        guard l.valid, (0.15...0.800001).contains(l.delay),
              ["Right ⌘","Right ⌥","Right ⇧"].contains(l.trigger),
              Set(l.symbols.compactMap(\.base))==Set(Glyph.allCases) else {return false}
        return l.symbols.allSatisfy { s in
            guard clean(s.name), s.name.count<=32, !s.id.isEmpty, s.id.utf8.count<=100, clean(s.id),
                  s.points.allSatisfy({(-0.001...100.001).contains($0.x) && (-0.001...100.001).contains($0.y)}) else {return false}
            if let base=s.base {
                return s.name==base.rawValue && s.points.count==base.example.count &&
                    zip(s.points,base.example).allSatisfy{Strokes.distance($0.0,$0.1)<0.001}
            }
            // Stored templates are already normalized. Resampling a wide or tall drawing
            // could reject a valid template by changing its path length.
            let bounds=Strokes.bounds(s.points)
            return s.points.count==49 && bounds.width>1 && bounds.height>1
        }
    }
    private func validate() throws {
        guard schemaVersion==Self.currentSchema, reminder?.valid==true, snooze?.valid==true else {
            throw BackupError("The reminder or snooze settings are missing or invalid.")
        }
        guard Self.validLayout(layout), profiles.valid,profiles.apps.allSatisfy({
            Self.validID($0.bundleID) && Self.clean($0.name) && Self.validLayout($0.layout)
        }) else {throw BackupError("A gesture, app profile or trackpad setting is invalid.")}
        guard options.valid, colors.valid, alerts.valid else {throw BackupError("Review the stat selections, colors and alert limits in this file.")}
        guard BindingKey(rawValue:barKey) != nil, BindingKey(rawValue:padKey) != nil,
              barKey != padKey || barKey==BindingKey.off.rawValue,
              [0,3,5,10,30].contains(delay), AwakeTime.valid(defaultMinutes) else {
            throw BackupError("A shortcut, auto-hide delay or timer duration is invalid.")
        }
    }
    private struct Place {
        let key:String
        let name:String
    }
    private mutating func mapApps(_ change:(inout Destination,Place) throws->Void) rethrows {
        func visit(_ l:inout Layout,_ id:String,_ owner:String) throws {
            for i in l.buttons.indices {
                try change(&l.buttons[i],Place(key:id+"/button/\(i)",name:owner+" · "+Layout.name(i)))
            }
            for i in l.symbols.indices {
                try change(&l.symbols[i].target,Place(key:id+"/symbol/"+l.symbols[i].id,name:owner+" · "+l.symbols[i].name))
            }
        }
        try visit(&layout,"","Default")
        for i in profiles.apps.indices {
            try visit(&profiles.apps[i].layout,profiles.apps[i].bundleID,profiles.apps[i].name)
        }
    }
    // The file identifies apps by bundle ID only, wherever they are installed. Missing
    // apps never block it. Each one is named so the person can reassign it.
    func export(resolve:Resolve) throws->(data:Data,missing:[String]) {
        try validate()
        var portable=self
        var missing=[String]()
        try portable.mapApps { target,place in
            if target.app==nil && target.bundleID==nil {return}
            guard target.action == .off, target.app != nil else {
                throw BackupError("An application assignment is invalid. Choose the application again before exporting.")
            }
            let name=place.name+" · "+target.title
            guard let id=target.bundleID, Self.validID(id) else {
                missing.append(name+" (left out, the app has no usable identifier)")
                target=Destination()
                return
            }
            if resolve(id)==nil {missing.append(name)}
            target.app=Self.marker
        }
        let encoder=JSONEncoder()
        encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        let result=try encoder.encode(portable)
        guard result.count<=Self.limit else {throw BackupError("This backup exceeds the 8 MB limit.")}
        return (result,missing)
    }
    // App assignments of a recovery copy, kept in local preferences next to the layouts
    // they came from. The file itself still holds no paths.
    typealias Assignments=[String:Destination]
    var assignments:Assignments {
        var copy=self
        var result=Assignments()
        copy.mapApps { target,place in
            if target.app != nil {result[place.key]=target}
        }
        return result
    }
    static func decode(_ data:Data,preserving current:Self?=nil,recovering kept:Assignments=[:],
                       resolve:Resolve) throws->(settings:Self,missing:[String]) {
        guard data.count<=limit else {throw BackupError("Choose a Foldbar backup under 8 MB.")}
        let decoder=JSONDecoder()
        struct Header:Decodable {let schemaVersion:Int}
        guard let header=try? decoder.decode(Header.self,from:data) else {throw BackupError("Choose a Foldbar settings JSON file.")}
        guard header.schemaVersion==1 || header.schemaVersion==currentSchema else {
            throw BackupError("Unsupported backup version. Choose a Foldbar settings file with schema 1 or 2.")
        }
        guard var value=try? decoder.decode(Self.self,from:data) else {throw BackupError("This file is incomplete or contains unsupported settings.")}
        if value.schemaVersion==1 {
            guard value.reminder==nil, value.snooze==nil else {
                throw BackupError("A Foldbar 2.8 file cannot contain reminder or snooze settings.")
            }
            // Never let an older file enable or reset these settings on this Mac.
            guard let current else {throw BackupError("Preview this Foldbar 2.8 backup against your current settings.")}
            value.schemaVersion=currentSchema
            value.reminder=current.reminder
            value.snooze=current.snooze
        }
        try value.validate()
        var missing=[String]()
        try value.mapApps { target,place in
            let previous=kept[place.key]
            if target.app==nil && target.bundleID==nil {
                // An app without a usable ID was left out of the recovery copy.
                if target.action == .off,let previous,previous.bundleID.map(validID) != true {target=previous}
                return
            }
            guard target.action == .off, let id=target.bundleID, validID(id), target.app==marker else {
                throw BackupError("An application assignment in this file is invalid.")
            }
            if let previous,previous.bundleID==id {
                target=previous
            } else if let local=resolve(id) {
                target.app=local
            } else {
                missing.append(place.name+" · "+id)
                target=Destination()
            }
        }
        return (value,missing)
    }
    static func contents(_ url:URL) throws->Data {
        let info=try url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey])
        guard info.isRegularFile==true, let size=info.fileSize,size<=limit else {throw BackupError("Choose a Foldbar settings file under 8 MB.")}
        return try Data(contentsOf:url)
    }
    // The caller performs no writes to live settings until this rollback copy is verified.
    // Installed apps don't matter here. Keep the assignments to bring each one back as it was.
    func saveRecovery(to url:URL) throws {
        let copy=try export(resolve:{_ in nil}).data
        guard try Self.decode(copy,recovering:assignments,resolve:{_ in nil}).settings==self else {throw BackupError("The recovery copy could not be verified.")}
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try copy.write(to:url,options:.atomic)
        guard try Data(contentsOf:url)==copy else {throw BackupError("The recovery copy could not be verified.")}
    }

    // The preview is generated from the validated, locally resolved model.
    func changes(from old:Self)->[String] {
        var lines=[String]()
        func compare(_ label:String,_ before:String,_ after:String) {
            if before != after {lines.append(label+" · "+before+" → "+after)}
        }
        func toggle(_ label:String,_ before:Bool,_ after:Bool) {
            compare(label,before ? "On":"Off",after ? "On":"Off")
        }
        func title(_ d:Destination)->String {d.app ?? d.title}
        func diff(_ label:String,_ a:Layout?,_ b:Layout?) {
            guard a != b else {return}
            if b==nil {lines.append("Remove profile · "+label);return}
            guard let b else {return}
            if a==nil {lines.append("Add profile · "+label)}
            let a=a ?? Layout()
            for i in b.buttons.indices {
                compare(label+" · "+Layout.name(i),title(a.buttons[i]),title(b.buttons[i]))
            }
            let before=Dictionary(uniqueKeysWithValues:a.symbols.map{($0.id,$0)})
            let after=Dictionary(uniqueKeysWithValues:b.symbols.map{($0.id,$0)})
            for symbol in a.symbols where after[symbol.id]==nil {lines.append(label+" · Remove "+symbol.name+" ("+title(symbol.target)+")")}
            for symbol in b.symbols {
                let key=label+" · "+symbol.name
                if let previous=before[symbol.id] {
                    compare(key,title(previous.target),title(symbol.target))
                    if previous.name != symbol.name || previous.points != symbol.points {lines.append(key+" · Updated symbol")}
                } else {lines.append(key+" · Added → "+title(symbol.target))}
            }
            func edge(_ e:Edge)->String {e.kind.rawValue+" "+String(format:"%.2f×",e.gain)+(e.inverted ? " inverted":"")}
            compare(label+" · Left edge",edge(a.left),edge(b.left))
            compare(label+" · Right edge",edge(a.right),edge(b.right))
            compare(label+" · Activation",a.trigger+" · \(a.delay)s",b.trigger+" · \(b.delay)s")
            toggle(label+" · Physical zones",a.physical,b.physical)
            if a.rail != b.rail || a.band != b.band {lines.append(label+" · Updated edge and row sizes")}
        }
        diff("Default",old.layout,layout)
        for app in old.profiles.apps where profiles.find(app.bundleID)==nil {diff(app.name+" ("+app.bundleID+")",app.layout,nil)}
        for app in profiles.apps {
            let previous=old.profiles.find(app.bundleID)
            if let previous {compare(app.bundleID,previous.name,app.name)}
            diff(app.name+" ("+app.bundleID+")",previous?.layout,app.layout)
        }
        toggle("Automatic profiles",old.profiles.enabled,profiles.enabled)
        toggle("Hold for gestures",old.hold,hold)
        compare("At launch",old.practiceAtLaunch ? "Practice":"Live",practiceAtLaunch ? "Practice":"Live")
        compare("Toggle icons",old.barKey,barKey)
        compare("Gesture pad",old.padKey,padKey)
        toggle("Reveal on hover",old.hover,hover)
        compare("Auto-hide",old.delay==0 ? "Manual":"\(old.delay)s",delay==0 ? "Manual":"\(delay)s")
        compare("Keep Awake duration",AwakeTime.name(old.defaultMinutes),AwakeTime.name(defaultMinutes))
        toggle("Keep Awake at launch",old.startAwake,startAwake)
        toggle("Keep display awake",old.keepDisplay,keepDisplay)
        toggle("End on sleep",old.endOnSleep,endOnSleep)
        toggle("Terminal jobs and Shortcuts",old.jobs,jobs)
        toggle("Timer expiry signal",old.endings,endings)
        if let before=old.reminder,let after=reminder {
            func lead(_ seconds:Int)->String {seconds==0 ? "Off":ReminderSettings.name(seconds)+" before expiry"}
            compare("Keep Awake reminder",lead(before.leadSeconds),lead(after.leadSeconds))
            toggle("Reminder banner",before.banner,after.banner)
        }
        if let before=old.snooze,let after=snooze {
            func morning(_ settings:SnoozeSettings)->String {
                String(format:"%02d:%02d",settings.morningHour,settings.morningMinute)
            }
            if before.preferred != after.preferred {
                compare("Default alert snooze",before.label(before.preferred),after.label(after.preferred))
            }
            compare("Custom snooze",AwakeTime.name(before.customMinutes),AwakeTime.name(after.customMinutes))
            compare("Morning snooze ends",morning(before),morning(after))
        }
        if options != old.options {
            toggle("Show menu bar stats",old.options.enabled,options.enabled)
            compare("Pins",old.options.pins.map(\.tag).joined(separator:", "),options.pins.map(\.tag).joined(separator:", "))
            lines.append("Stats · "+options.style.rawValue+" · \(options.interval)s refresh")
            toggle("Mini graphs",old.options.graphs,options.graphs)
            toggle("Icon labels",old.options.icons,options.icons)
            toggle("Slow refresh on battery",old.options.economical,options.economical)
            toggle("Memory in GiB",old.options.ramGB,options.ramGB)
            toggle("Network in bits",old.options.bits,options.bits)
            compare("Rotate every","\(old.options.rotateEvery)s","\(options.rotateEvery)s")
        }
        if colors != old.colors {
            let names=Metric.allCases.filter{colors[$0] != old.colors[$0]}.map(\.rawValue)
            lines.append(names.isEmpty ? "Stat colors · Updated display settings":"Colors and limits · "+names.joined(separator:", "))
        }
        if alerts != old.alerts {
            lines.append("Stat alerts · \(alerts.enabledCount) enabled after restore")
            for metric in Metric.allCases where alerts[metric] != old.alerts[metric] {
                let rule=alerts[metric]
                let details=rule.trigger == .off ? "Off" : rule.trigger.rawValue+" for \(rule.duration)s · \(rule.cooldown)s cooldown"
                lines.append(metric.rawValue+" alert · "+details)
            }
        }
        if lines.isEmpty && self != old {lines.append("Update profile ordering")}
        return lines
    }
}
