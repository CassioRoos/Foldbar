import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
private extension FoldbarBackup {
    static func current(_ model:Foldbar)->Self {
        let engine=model.engine, monitor=model.monitor
        return Self(layout:engine.defaultLayout,profiles:engine.profiles,
                    options:monitor.options,colors:monitor.ink,alerts:monitor.alerts,
                    barKey:engine.key1.rawValue,padKey:engine.key2.rawValue,
                    delay:model.delay,hover:engine.hover,hold:engine.hold,practiceAtLaunch:engine.practiceAtLaunch,
                    jobs:engine.jobs,endings:engine.endings,defaultMinutes:engine.defaultMinutes,
                    startAwake:engine.startAwake,endOnSleep:engine.endOnSleep,keepDisplay:engine.keepDisplay,
                    reminder:engine.reminder,snooze:monitor.snooze)
    }
    static func list(_ names:[String])->String {
        let shown=names.prefix(5).joined(separator:"\n")
        return names.count>5 ? shown+"\nand \(names.count-5) more":shown
    }
    static func localApp(_ id:String)->String? {
        guard let original=NSWorkspace.shared.urlForApplication(withBundleIdentifier:id),
              original.isFileURL,original.host?.isEmpty != false else {return nil}
        let url=original.resolvingSymlinksInPath()
        guard url.pathExtension.lowercased()=="app", url.isFileURL,
              let properties=try? url.resourceValues(forKeys:[.volumeIsLocalKey,.isDirectoryKey]),
              properties.volumeIsLocal==true, properties.isDirectory==true,
              let app=Bundle(url:url), app.bundleIdentifier==id, app.executableURL != nil else {return nil}
        return original.path
    }
    func apply(_ model:Foldbar) throws {
        guard let first=BindingKey(rawValue:barKey),let second=BindingKey(rawValue:padKey) else {
            throw BackupError("One of the shortcuts is unavailable.")
        }
        guard let reminder,let snooze,reminder.valid,snooze.valid else {
            throw BackupError("Preview the reminder and snooze settings again before restoring.")
        }
        let engine=model.engine, monitor=model.monitor
        // Current Practice/Live mode, open session deadlines, notices and login remain local.
        engine.restoreLayouts(defaultLayout:layout,profiles:profiles)
        if engine.key1 != first || engine.key2 != second {
            engine.key1=first
            engine.key2=second
            engine.changeKeys()
        }
        if engine.hold != hold {engine.hold=hold}
        model.delay=delay
        engine.hover=hover
        engine.practiceAtLaunch=practiceAtLaunch
        engine.jobs=jobs
        engine.endings=endings
        engine.defaultMinutes=defaultMinutes
        engine.startAwake=startAwake
        engine.endOnSleep=endOnSleep
        if engine.keepDisplay != keepDisplay {engine.keepDisplay=keepDisplay}
        // Avoid re-arming a pending reminder or restarting an active snooze on a
        // legacy restore. Neither active deadline belongs in a preference backup.
        if engine.reminder != reminder {engine.reminder=reminder}
        if monitor.snooze != snooze {monitor.snooze=snooze}
        monitor.ink=colors
        monitor.alerts=alerts
        monitor.options=options
        model.drawBar()
    }
}

struct BackupSettings:View {
    let model:Foldbar
    @State private var show=false
    var body:some View {
        Button("Backups…") {show=true}
            .help("Export settings or preview a restore")
            .sheet(isPresented:$show) {BackupSheet(model:model)}
    }
}

private struct BackupSheet:View {
    let model:Foldbar
    @Environment(\.dismiss) private var dismiss
    private struct Preview {
        let file:Data
        let kept:FoldbarBackup.Assignments
        let missing:[String]
        let name:String
        let original:FoldbarBackup
        let next:FoldbarBackup
        let changes:[String]
    }
    @State private var preview:Preview?
    @State private var message=""
    @State private var failed=false
    private var recovery:URL? {
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first?
            .appendingPathComponent("Foldbar",isDirectory:true).appendingPathComponent("Before Restore.json")
    }
    private static let assignmentsKey="recoveryAssignments"
    private var savedAssignments:FoldbarBackup.Assignments {
        UserDefaults.standard.data(forKey:Self.assignmentsKey)
            .flatMap{try? JSONDecoder().decode(FoldbarBackup.Assignments.self,from:$0)} ?? [:]
    }
    private func isRecovery(_ url:URL)->Bool {
        url.resolvingSymlinksInPath()==recovery?.resolvingSymlinksInPath()
    }
    private var canUndo:Bool {recovery.map{FileManager.default.fileExists(atPath:$0.path)} ?? false}
    private func attempt(_ action:() throws->Void) {
        failed=false
        message=""
        do {try action()} catch {failed=true;message=error.localizedDescription}
    }
    private func export() {
        attempt {
            let (data,missing)=try FoldbarBackup.current(model).export(resolve:FoldbarBackup.localApp)
            let panel=NSSavePanel()
            panel.title="Export Foldbar settings"
            panel.nameFieldStringValue="Foldbar Settings.json"
            panel.allowedContentTypes=[.json]
            panel.canCreateDirectories=true
            guard panel.runModal() == .OK, let url=panel.url else {return}
            guard !isRecovery(url) else {
                throw BackupError("Pick another name to keep the automatic recovery copy.")
            }
            try data.write(to:url,options:.atomic)
            message="Saved "+url.lastPathComponent
            if !missing.isEmpty {
                message+=". These assigned apps weren’t found on this Mac:\n"+FoldbarBackup.list(missing)
            }
        }
    }
    private func load(_ url:URL) {
        attempt {
            let original=FoldbarBackup.current(model)
            let file=try FoldbarBackup.contents(url)
            // Local paths come from preferences, never from the file being read.
            let kept=isRecovery(url) ? savedAssignments:[:]
            let (next,missing)=try FoldbarBackup.decode(file,preserving:original,recovering:kept,resolve:FoldbarBackup.localApp)
            let changes=next.changes(from:original)
            if changes.isEmpty {
                message="These settings already match Foldbar."
                if !missing.isEmpty {message+=" These assignments need apps missing on this Mac:\n"+FoldbarBackup.list(missing)}
                return
            }
            preview=Preview(file:file,kept:kept,missing:missing,name:url.lastPathComponent,original:original,next:next,changes:changes)
        }
    }
    private func choose() {
        let panel=NSOpenPanel()
        panel.title="Choose a Foldbar settings file"
        panel.prompt="Preview"
        panel.allowedContentTypes=[.json]
        panel.canChooseDirectories=false
        panel.allowsMultipleSelection=false
        if panel.runModal() == .OK, let url=panel.url {load(url)}
    }
    private func restore(_ p:Preview) {
        attempt {
            guard let recovery else {throw BackupError("The recovery folder is unavailable. No changes made.")}
            guard FoldbarBackup.current(model)==p.original else {
                throw BackupError("Your settings changed. Cancel and preview again before restoring.")
            }
            // Recheck destinations immediately before applying the exact model the user reviewed.
            let latest=try FoldbarBackup.decode(p.file,preserving:p.original,recovering:p.kept,resolve:FoldbarBackup.localApp)
            guard latest.settings==p.next, latest.missing==p.missing else {
                throw BackupError("An assigned app was moved, added or removed. Cancel and preview again before restoring.")
            }
            try p.original.saveRecovery(to:recovery)
            UserDefaults.standard.set(try JSONEncoder().encode(p.original.assignments),forKey:Self.assignmentsKey)
            try p.next.apply(model)
            preview=nil
            message="Settings restored. The previous settings are available below."
            if !model.engine.keyWarning.isEmpty {message+=" "+model.engine.keyWarning}
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Label(preview==nil ? "Settings backups":"Review changes",systemImage:"externaldrive.badge.timemachine")
                .font(.title2.bold())
            if let p=preview {
                Text(p.name).font(.headline).lineLimit(1).truncationMode(.middle)
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:9) {
                        if !p.missing.isEmpty {
                            WarningLabel("Apps missing on this Mac. These assignments will be left unassigned:").fontWeight(.medium)
                            ForEach(p.missing.indices,id:\.self) {i in
                                Text(p.missing[i]).frame(maxWidth:.infinity,alignment:.leading)
                            }
                            Divider()
                        }
                        ForEach(p.changes.indices,id:\.self) { i in
                            Text(p.changes[i]).frame(maxWidth:.infinity,alignment:.leading)
                            if i+1<p.changes.count {Divider()}
                        }
                    }.padding(12)
                }.frame(height:232).background(Color.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
                Text("Restore saves one recovery copy. Your current gesture mode, timer deadline and active snooze stay unchanged. New assignments work immediately in Live mode.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            } else {
                Text("Save your layouts, app profiles, symbols, shortcuts, stat rules, snooze and timer preferences in a JSON file. Restoring a Foldbar 2.8 file keeps your current reminder and snooze preferences.")
                    .fixedSize(horizontal:false,vertical:true)
                HStack(spacing:14) {
                    Button {export()} label:{Label("Export settings…",systemImage:"square.and.arrow.up")}
                    Button {choose()} label:{Label("Restore from file…",systemImage:"square.and.arrow.down")}
                }
                Divider()
                Text("Recovery copy").font(.headline)
                Text("Foldbar saves your previous settings on this Mac before each restore. Preview them to undo the last restore.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                Button("Preview previous settings"){if let recovery {load(recovery)}}.disabled(!canUndo)
                Divider()
                Text("Files include app identifiers and saved symbol shapes. They exclude recent activity, readings, live touches, running timers, active snoozes, login registration and permissions.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            if !message.isEmpty {
                Group {
                    if failed {WarningLabel(message)} else {Label(message,systemImage:"checkmark.circle")}
                }.font(.callout).fixedSize(horizontal:false,vertical:true)
            }
            HStack {
                Spacer()
                if let p=preview {
                    Button("Cancel"){preview=nil;message=""}.keyboardShortcut(.cancelAction)
                    Button("Restore settings"){restore(p)}.buttonStyle(.borderedProminent)
                } else {Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)}
            }
        }.padding(24).frame(width:548)
    }
}

#if FOLDBAR_TESTS
extension FoldbarBackup {
    @MainActor static func testLiveRestore() throws {
        precondition(Bundle.main.bundleIdentifier != "io.github.CassioRoos.Foldbar")
        // This model has no status items, sleep assertion, sensor sampling or global
        // listeners. Use an isolated executable domain and synthetic session time.
        let model=Foldbar()
        let engine=model.engine, monitor=model.monitor
        engine.practice=true
        engine.reminder=ReminderSettings(leadSeconds:30,banner:false)
        let end=Date().addingTimeInterval(3600)
        engine.deadline=end
        engine.tick(now:end.addingTimeInterval(-29))
        precondition(engine.reminderSent && engine.latest == .reminder)
        monitor.alerts[.cpu].trigger = .warning
        monitor.snoozeAlerts(.hour)
        let until=monitor.snoozeUntil
        defer {monitor.resumeAlerts();engine.deadline=nil}
        precondition(until != nil && monitor.isSnoozed)
        let old=Self.current(model)
        var next=old
        next.reminder?.leadSeconds=120
        next.reminder?.banner=true
        next.snooze?.customMinutes=98
        next.snooze?.preferred = .custom
        next.options.pins=[.cpu,.ram,.gpu]
        next.alerts[.cpu].duration=120
        let encoded=try next.export(resolve:{_ in nil}).data
        let restored=try Self.decode(encoded,preserving:old,resolve:{_ in nil}).settings
        try restored.apply(model)
        precondition(Self.current(model)==next && engine.practice)
        precondition(engine.deadline==end && engine.reminderSent && engine.notices.count==1)
        precondition(monitor.isSnoozed && monitor.snoozeUntil==until)
        var legacy=old
        legacy.schemaVersion=1
        legacy.reminder=nil
        legacy.snooze=nil
        let oldFile=try JSONEncoder().encode(legacy)
        let upgrade=try Self.decode(oldFile,preserving:Self.current(model),resolve:{_ in nil}).settings
        try upgrade.apply(model)
        precondition(monitor.options==old.options && monitor.snooze==next.snooze && engine.reminder==next.reminder)
        precondition(engine.reminderSent && engine.deadline==end && monitor.snoozeUntil==until)
        precondition(engine.practice && engine.notices.count==1)
        print("Passed live restore in an isolated model, preserving gesture mode, timer deadline, reminder delivery state and active snooze")
    }
}
#endif
