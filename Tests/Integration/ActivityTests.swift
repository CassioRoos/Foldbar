import AppKit

@MainActor enum ActivityTests {
    static func run() {
        // An unbundled test program saves preferences under its own file name. Remember
        // whether that domain is new, so cleanup never removes one this run didn't create.
        let domain=ProcessInfo.processInfo.processName
        precondition(Bundle.main.bundleIdentifier==nil && domain != "Foldbar")
        let plist=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Preferences/"+domain+".plist")
        let ownsDomain=UserDefaults.standard.persistentDomain(forName:domain)==nil && !FileManager.default.fileExists(atPath:plist.path)
        _ = NSApplication.shared
        let engine = Engine()
        engine.tracker.engine = engine
        precondition(!engine.active)
        engine.practice = true
        engine.perform(.awake)
        engine.launch(Destination(action:.awake))
        precondition(!engine.active)
        engine.practice = false
        engine.perform(.awake)
        precondition(engine.active && engine.deadline != nil)
        engine.perform(.awake)
        precondition(!engine.active && engine.deadline == nil)
        for n in AwakeTime.presets + [45,75,1440] {
            engine.keep(n)
            precondition(engine.active)
            if let d = engine.deadline {
                precondition(abs(d.timeIntervalSinceNow-Double(n*60)) < 2)
                engine.extendSession()
                precondition(engine.deadline!.timeIntervalSince(d) == 900)
            } else {precondition(n == -1)}
            engine.keep(0)
            precondition(!engine.active && engine.deadline == nil)
        }
        engine.keep(1)
        engine.deadline = Date().addingTimeInterval(-2)
        engine.extendSession()
        precondition(!engine.active && engine.latest == .awake && engine.notices.count==1)
        engine.tick()
        precondition(engine.notices.count==1)
        for _ in 0...25 {engine.add(.test)}
        precondition(engine.notices.count == 20)
        engine.clear()
        precondition(engine.notices.isEmpty)
        print("Passed practice/live action guards, timer starts, stops, extensions, expiration and activity history checks")
        engine.keep(1)
        engine.deadline=Date().addingTimeInterval(0.15)
        let end=Date().addingTimeInterval(1.5)
        while Date()<end && engine.active {RunLoop.main.run(mode:.eventTracking,before:end)}
        precondition(!engine.active && engine.notices.count==1)
        print("Passed Keep Awake expiration while tracking menu events")
        engine.clear()
        let channel=Notification.Name("Foldbar-test-"+UUID().uuidString)
        engine.listenForActivity(channel)
        func post(_ input:String,_ expected:Signal?,on channel:Notification.Name,to engine:Engine) {
            let count=engine.notices.count
            DistributedNotificationCenter.default().postNotificationName(channel,object:input,userInfo:nil,deliverImmediately:true)
            let timeout=Date().addingTimeInterval(expected==nil ? 0.18:2)
            while Date()<timeout && count==engine.notices.count {
                RunLoop.main.run(until:Date().addingTimeInterval(0.02))
            }
            if let expected {precondition(engine.notices.count==count+1 && engine.latest==expected)}
            else {precondition(engine.notices.count==count)}
        }
        func post(_ input:String,_ expected:Signal?) {post(input,expected,on:channel,to:engine)}
        for (token,signal) in Signal.external {post(token,signal)}
        post("Job finished",.job);post("Job failed",.error);post("Shortcut finished",.shortcut)
        for invalid in ["","untrusted text",Signal.awake.rawValue,Signal.critical.rawValue] {post(invalid,nil)}
        engine.jobs=false;post("job",nil);post("shortcut",nil)
        engine.clear()
        engine.endings=false
        engine.keep(1);engine.deadline=Date().addingTimeInterval(-1);engine.tick()
        precondition(engine.notices.isEmpty)
        engine.add(.critical,detail:"CPU · Critical · 1 min")
        precondition(engine.notices.first?.title=="CPU · Critical · 1 min" && engine.latest?.isUrgent == true)
        engine.add(.warning);precondition(engine.latest?.isUrgent==false)
        engine.clear()
        print("Passed isolated Activity delivery, filters, legacy names, independent timer control, urgency and clearing")
        // One-click gesture edits undo one choice at a time and never cross an import.
        let undo=UndoManager()
        undo.groupsByEvent=false
        func act(_ edit:()->Void) {undo.beginUndoGrouping();edit();undo.endUndoGrouping()}
        let original=engine.layout.buttons[0],startDelay=engine.layout.delay
        act{engine.assign(Destination(action:.mute),to:.button(0),undo:undo)}
        precondition(engine.layout.buttons[0].action == .mute && undo.canUndo)
        engine.layout.delay=0.6
        undo.undo();precondition(engine.layout.buttons[0]==original && engine.layout.delay==0.6)
        undo.redo();precondition(engine.layout.buttons[0].action == .mute)
        undo.undo();engine.layout.delay=startDelay
        let count=engine.layout.symbols.count
        engine.layout.symbols.append(SymbolModel(id:"undo-test",name:"Undo",points:Glyph.zig.example,target:Destination(action:.mute)))
        act{engine.removeSymbol("undo-test",undo:undo)};precondition(engine.layout.symbols.count==count)
        undo.undo();precondition(engine.layout.symbols.last?.target.action == .mute)
        undo.redo();precondition(engine.layout.symbols.count==count)
        act{engine.assign(Destination(action:.mute),to:.button(1),undo:undo)}
        engine.restoreLayouts(defaultLayout:.initial(),profiles:GestureProfiles());precondition(!undo.canUndo)
        engine.addProfile(AppProfile(bundleID:"test.undo",name:"Undo",layout:.initial()))
        act{engine.assign(Destination(action:.mute),to:.button(1),undo:undo)}
        engine.resetSelectedProfile();precondition(!undo.canUndo && engine.layout.buttons[1].empty)
        act{engine.assign(Destination(action:.mute),to:.button(1),undo:undo)}
        engine.removeSelectedProfile();precondition(!undo.canUndo && engine.selectedProfileID==nil)
        print("Passed undo and redo of gesture edits")
        let l=Layout.initial()
        precondition(SetupChecks.keyIssue(.off,.off,warning:"")==nil)
        precondition(SetupChecks.keyIssue(.b,.b,warning:"") != nil)
        precondition(SetupChecks.keyIssue(.b,.g,warning:"In use")=="In use")
        precondition(SetupChecks.overlaps(l.symbols).isEmpty)
        let raw=Glyph.zig.example
        let testShape=SymbolModel(id:"duplicate",name:"Another Z",points:Strokes.sample(raw).map{CGPoint(x:100*$0.x,y:100*$0.y)})
        precondition(SetupChecks.overlaps(l.symbols+[testShape]).count==1)
        var withApp=l
        withApp.buttons[3]=Destination(action:.chat)
        precondition(SetupChecks.missing(withApp,available:{_ in false})==["Top 4 · ChatGPT app"])
        for zone in [Layout.Zone.button(0),.edge(true),.center] {
            let r=l.zoneRect(zone,size:.zero)
            precondition(r.size.width>=0 && r.size.height>=0)
        }
        print("Passed shortcut conflicts, gesture overlaps, missing app detection and zero-size layout checks")
        checkSnooze(Foldbar()) {post($0,$1,on:$2,to:$3)}
        checkBanner()
        try! FoldbarBackup.testLiveRestore()
        if ownsDomain {removePreferences(domain,at:plist)}
    }
    private static func removePreferences(_ domain:String,at plist:URL) {
        UserDefaults.standard.removePersistentDomain(forName:domain)
        CFPreferencesAppSynchronize(domain as CFString)
        // macOS writes the emptied domain a few seconds later. Deleting the file sooner
        // only brings it back.
        let limit=Date().addingTimeInterval(20)
        while Date()<limit,let saved=NSDictionary(contentsOf:plist),saved.count>0 {
            RunLoop.main.run(until:Date().addingTimeInterval(0.1))
        }
        guard let saved=NSDictionary(contentsOf:plist),saved.count==0 else {
            print("Left "+plist.lastPathComponent+" in place because macOS hasn’t emptied it")
            return
        }
        try? FileManager.default.removeItem(at:plist)
        print("Removed the preferences saved by this test run")
    }
    private static func checkBanner() {
        let panel=BannerPanel(contentRect:NSRect(x:0,y:0,width:10,height:10),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:true)
        precondition(!panel.canBecomeKey && !panel.canBecomeMain)
        print("Passed Keep Awake banner focus check")
    }
    // Jobs and reminders must reach the same app whose stat alerts are paused.
    private static func checkSnooze(_ app:Foldbar,post send:(String,Signal?,Notification.Name,Engine)->Void) {
        let engine=app.engine
        let channel=Notification.Name("Foldbar-test-"+UUID().uuidString)
        engine.listenForActivity(channel)
        func post(_ input:String,_ expected:Signal?) {send(input,expected,channel,engine)}
        engine.jobs=true
        engine.endings=false
        let meter=app.monitor
        meter.snooze=SnoozeSettings(preferred:.custom,customMinutes:21,morningHour:9,morningMinute:15)
        let menu=app.snoozeMenu().submenu!
        let choices=menu.items.filter{$0.representedObject is String}
        precondition(choices.count==4 && choices[0].representedObject as? String == SnoozePreset.custom.rawValue)
        app.snoozeStatAlerts(choices[0])
        precondition(meter.isSnoozed && abs(meter.snoozeUntil!.timeIntervalSinceNow-1260)<3)
        precondition(app.snoozeMenu().submenu!.items.first?.title=="Resume stat alerts")
        let deadline=meter.snoozeUntil!
        post("shortcut",.shortcut);post("error",.error);post("job",.job)
        post(Signal.reminder.rawValue,nil)
        engine.clear()
        var banners=[String]()
        var dismissCount=0
        engine.onReminder={banners.append($0)}
        engine.onReminderDismiss={dismissCount+=1}
        engine.reminder=ReminderSettings(leadSeconds:30,banner:true)
        engine.keep(1)
        let original=engine.deadline!,due=engine.reminderDue!
        precondition(original.timeIntervalSince(due)==30)
        engine.tick(now:due.addingTimeInterval(-0.1))
        precondition(engine.notices.isEmpty)
        engine.tick(now:due);engine.tick(now:due.addingTimeInterval(2))
        precondition(banners.count==1 && engine.reminderSent && engine.notices.map(\.kind)==[.reminder])
        precondition(meter.isSnoozed && engine.canExtend(from:engine.notices[0]))
        precondition(ReminderBanner.canExtend(captured:original,current:engine.deadline,now:due))
        precondition(!ReminderBanner.canExtend(captured:original,current:engine.deadline,now:original))
        let dismissed=dismissCount
        engine.extendSession()
        precondition(engine.deadline!.timeIntervalSince(original)==900 && dismissCount>dismissed)
        // The new deadline hasn't sent a reminder, so the old row can't extend it.
        precondition(!engine.canExtend(from:engine.notices[0]))
        precondition(!ReminderBanner.canExtend(captured:original,current:engine.deadline,now:due))
        precondition(!ReminderBanner.canExtend(captured:nil,current:nil,now:due))
        engine.reminder.banner=false
        engine.tick(now:engine.reminderDue!)
        precondition(banners.count==1 && engine.notices.map(\.kind)==[.reminder,.reminder])
        precondition(engine.canExtend(from:engine.notices[0]) && !engine.canExtend(from:engine.notices[1]))
        engine.tick(now:engine.deadline!)
        precondition(!engine.active && engine.notices.count==2 && !engine.canExtend(from:engine.notices[0]))
        engine.endings=true
        engine.keep(1)
        engine.tick(now:engine.reminderDue!)
        engine.tick(now:engine.deadline!)
        precondition(engine.notices.prefix(2).map(\.kind)==[.awake,.reminder])
        engine.clear()
        engine.keep(-1)
        precondition(engine.reminderDue==nil)
        engine.keep(0)
        engine.reminder=ReminderSettings(leadSeconds:300,banner:true)
        engine.keep(1)
        precondition(engine.reminderDue==nil)
        engine.keep(30)
        precondition(abs(engine.reminderDue!.timeIntervalSinceNow-1500)<3)
        engine.reminder.leadSeconds=0
        precondition(engine.reminderDue==nil)
        engine.keep(0)
        precondition(engine.notices.isEmpty && meter.snoozeUntil==deadline)
        app.resumeStatAlerts()
        precondition(!meter.isSnoozed && meter.snoozeUntil==nil && meter.snooze.customMinutes==21)
        print("Passed quick-menu actions, jobs and reminders during snooze, deadline guards, extension and independent banner/expiry options")
    }
}
