import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor final class Keys {
    private var local:Any?
    private(set) var active = [UInt32:BindingKey]()
    private var previous: (UInt32, TimeInterval)?
    private func dispatch(_ id:UInt32) {
        let now = ProcessInfo.processInfo.systemUptime
        if let (last,time) = previous, last == id && now-time < 0.13 {return}
        previous = (id,now)
        action?(id)
    }
    var handler: EventHandlerRef?
    private var keys = [BindingKey:EventHotKeyRef]()
    var action: ((UInt32)->Void)?
    func start(_ callback: @escaping (UInt32)->Void) {
        action = callback
        // Key events delivered directly to Foldbar windows may bypass global hot keys.
        local = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
            guard let self, !event.isARepeat,
                  event.modifierFlags.intersection([.command,.option,.control,.shift]) == [.control,.option],
                  let key = self.active.first(where: { $0.value.code == Int(event.keyCode) })?.key else {return event}
            self.dispatch(key)
            return nil
        }
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{ _,event,ctx in
            guard let event, let ctx else {return OSStatus(eventNotHandledErr)}
            var id = EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr, id.signature == 0x464f4c44 else {return OSStatus(eventNotHandledErr)}
            let ref = Unmanaged<Keys>.fromOpaque(ctx).takeUnretainedValue()
            let value = id.id
            MainActor.assumeIsolated {ref.dispatch(value)}
            return noErr
        },1,&kind,Unmanaged.passUnretained(self).toOpaque(),&handler)
    }
    // Returns the changes macOS refused. Their previous shortcuts stay registered.
    func bind(_ wanted:[(id:UInt32,key:BindingKey)]) -> [(id:UInt32,key:BindingKey)] {
        let result = ShortcutPlan.apply(wanted,over:active,off:.off,claim:{ key,id in
            var ref: EventHotKeyRef?
            guard handler != nil, RegisterEventHotKey(UInt32(key.code), UInt32(controlKey|optionKey),
                  EventHotKeyID(signature:0x464f4c44,id:id),GetApplicationEventTarget(),OptionBits(kEventHotKeyExclusive),&ref) == noErr else {return false}
            keys[key] = ref
            return true
        },release:{ key in
            if let old = keys.removeValue(forKey:key) {UnregisterEventHotKey(old)}
        })
        active = result.active
        return result.refused
    }
}
@MainActor final class Engine: ObservableObject {
    weak var owner: Foldbar?
    private let defaults = UserDefaults.standard
    private let keys = Keys()
    private var activity: NSObjectProtocol?
    private var clock: Timer?
    @Published var defaultMinutes:Int = {
        let n = UserDefaults.standard.integer(forKey:"awakeMinutes")
        return AwakeTime.valid(n) ? n : 30
    }() {didSet {defaults.set(defaultMinutes,forKey:"awakeMinutes")}}
    @Published var startAwake = UserDefaults.standard.bool(forKey:"startAwake") {
        didSet {defaults.set(startAwake,forKey:"startAwake")}
    }
    @Published var endOnSleep = UserDefaults.standard.bool(forKey:"endOnSleep") {
        didSet {defaults.set(endOnSleep,forKey:"endOnSleep")}
    }
    @Published var keepDisplay = UserDefaults.standard.object(forKey:"keepDisplay") as? Bool ?? true {
        didSet {
            defaults.set(keepDisplay,forKey:"keepDisplay")
            if active {applyAssertion()}
        }
    }
    private var reminderSchedule=ReminderSchedule()
    private var sleeping=false
    var onReminder:((String)->Void)?
    var onReminderDismiss:(()->Void)?
    var onReminderPreview:(()->Void)?
    var reminderDue:Date? {reminderSchedule.due}
    var reminderSent:Bool {reminderSchedule.delivered}
    @Published var reminder=ReminderSettings.restore() {
        didSet {
            guard reminder.valid else {reminder=oldValue;return}
            guard reminder != oldValue else {return}
            if let data=try? JSONEncoder().encode(reminder) {defaults.set(data,forKey:ReminderSettings.key)}
            reminderSchedule.configure(deadline:deadline,settings:reminder,now:Date())
            if !reminder.enabled || !reminder.banner {onReminderDismiss?()}
        }
    }
    @Published var deadline:Date? {
        didSet {
            guard oldValue != deadline else {return}
            reminderSchedule.configure(deadline:deadline,settings:reminder,now:Date())
            onReminderDismiss?()
        }
    }
    @Published var awakeText = "Off"
    @Published var notices: [Notice] = []
    @Published var practiceAtLaunch = StartMode.practice() {
        didSet {defaults.set(practiceAtLaunch,forKey:"practiceAtLaunch")}
    }
    @Published var practice = StartMode.practice() {
        didSet {
            guard practice != oldValue else {return}
            tracker.cancelForModeChange()
            deviceWarning = ""
            owner?.render()
        }
    }
    @Published var keyWarning = ""
    @Published var key1 = BindingKey(rawValue:UserDefaults.standard.string(forKey:"barKey") ?? "") ?? .b
    @Published var key2 = BindingKey(rawValue:UserDefaults.standard.string(forKey:"padKey") ?? "") ?? .g
    @Published var hover = UserDefaults.standard.object(forKey:"hover") as? Bool ?? true {
        didSet { defaults.set(hover,forKey:"hover"); owner?.updateTimer() }
    }
    @Published var hold = UserDefaults.standard.object(forKey:"hold") as? Bool ?? true {
        didSet {defaults.set(hold,forKey:"hold"); tracker.enable(hold)}
    }
    @Published var jobs = UserDefaults.standard.object(forKey:"jobs") as? Bool ?? true {
        didSet {defaults.set(jobs,forKey:"jobs")}
    }
    @Published var endings = UserDefaults.standard.object(forKey:"endings") as? Bool ?? true {
        didSet {defaults.set(endings,forKey:"endings")}
    }
    @Published private(set) var defaultLayout = Layout.restore()
    @Published private(set) var profiles = GestureProfiles.restore()
    @Published private(set) var selectedProfileID:String?
    private var foregroundID:String?

    var selectedProfileName:String {profiles.find(selectedProfileID)?.name ?? "Default"}
    // Only the editor selection can change the saved destination of a binding.
    // Switching foreground apps must never redirect an edit in progress.
    var layout:Layout {
        get {profiles.find(selectedProfileID)?.layout ?? defaultLayout}
        set {update(newValue,for:selectedProfileID)}
    }
    private func layout(for id:String?)->Layout? {
        id == nil ? defaultLayout : profiles.find(id)?.layout
    }
    private func update(_ value:Layout,for id:String?) {
        guard value.valid,let old=layout(for:id),value != old else {return}
        tracker.cancelForModeChange()
        if let id {
            guard let i=profiles.apps.firstIndex(where:{$0.bundleID==id}) else {return}
            profiles.apps[i].layout=value
            persistProfiles()
        } else {
            defaultLayout=value
            persistLayout()
        }
        tracker.syncPreview()
    }

    // One-click edits replace a saved choice, so each can be undone. Undo changes only that
    // choice and keeps any later slider or edge edits.
    enum Slot:Equatable {case button(Int), symbol(String)}
    private weak var undo:UndoManager?
    func assign(_ target:Destination,to slot:Slot,undo manager:UndoManager?) {
        assign(target,to:slot,profile:selectedProfileID,undo:manager)
    }
    private func assign(_ target:Destination,to slot:Slot,profile:String?,undo manager:UndoManager?) {
        guard var edited=layout(for:profile) else {return}
        let old:Destination,name:String
        switch slot {
        case .button(let i):
            guard edited.buttons.indices.contains(i) else {return}
            old=edited.buttons[i];name=Layout.name(i)
            edited.buttons[i]=target
        case .symbol(let id):
            guard let i=edited.symbols.firstIndex(where:{$0.id==id}) else {return}
            old=edited.symbols[i].target;name=edited.symbols[i].name
            edited.symbols[i].target=target
        }
        guard old != target else {return}
        update(edited,for:profile)
        register("Change "+name,manager,profile) {$0.assign(old,to:slot,profile:profile,undo:manager)}
    }
    func removeSymbol(_ id:String,undo manager:UndoManager?) {
        removeSymbol(id,profile:selectedProfileID,undo:manager)
    }
    private func removeSymbol(_ id:String,profile:String?,undo manager:UndoManager?) {
        guard var edited=layout(for:profile),let i=edited.symbols.firstIndex(where:{$0.id==id}),edited.symbols[i].base==nil else {return}
        let item=edited.symbols.remove(at:i)
        update(edited,for:profile)
        register("Delete "+item.name,manager,profile) {$0.insertSymbol(item,at:i,profile:profile,undo:manager)}
    }
    private func insertSymbol(_ item:SymbolModel,at i:Int,profile:String?,undo manager:UndoManager?) {
        guard var edited=layout(for:profile),!edited.symbols.contains(where:{$0.id==item.id}) else {return}
        edited.symbols.insert(item,at:min(i,edited.symbols.count))
        update(edited,for:profile)
        register("Delete "+item.name,manager,profile) {$0.removeSymbol(item.id,profile:profile,undo:manager)}
    }
    private func register(_ name:String,_ manager:UndoManager?,_ profile:String?,_ reverse:@escaping @MainActor (Engine)->Void) {
        guard let manager else {return}
        undo=manager
        manager.registerUndo(withTarget:self) { engine in
            MainActor.assumeIsolated {
                // Show the profile that changes. A removed profile has nothing left to undo.
                guard engine.layout(for:profile) != nil else {return}
                if engine.selectedProfileID != profile {engine.selectProfile(profile)}
                reverse(engine)
            }
        }
        manager.setActionName(name)
    }
    private func persistLayout() {
        if let data=try? JSONEncoder().encode(defaultLayout) {defaults.set(data,forKey:Layout.key)}
    }
    private func persistProfiles() {
        if let data=try? JSONEncoder().encode(profiles) {defaults.set(data,forKey:GestureProfiles.key)}
    }
    func selectProfile(_ id:String?) {
        guard id==nil || profiles.find(id) != nil else {return}
        tracker.cancelForModeChange()
        selectedProfileID=id
        tracker.syncPreview()
    }
    func addProfile(_ app:AppProfile) {
        guard app.valid else {return}
        if profiles.find(app.id)==nil {profiles.add(app);persistProfiles()}
        selectProfile(app.id)
    }
    func removeSelectedProfile() {
        guard let id=selectedProfileID else {return}
        undo?.removeAllActions(withTarget:self)
        selectProfile(nil)
        profiles.apps.removeAll{$0.id==id}
        persistProfiles()
    }
    // An older undo step must not leak into the fresh layout.
    func resetSelectedProfile() {
        guard selectedProfileID != nil else {return}
        undo?.removeAllActions(withTarget:self)
        layout=defaultLayout
    }
    func switchProfiles(_ on:Bool) {
        tracker.cancelForModeChange()
        profiles.enabled=on
        persistProfiles()
    }
    func restoreLayouts(defaultLayout:Layout,profiles:GestureProfiles) {
        guard defaultLayout.valid, profiles.valid else {return}
        tracker.cancelForModeChange()
        tracker.dismiss()
        // An older edit must not change the layout that was just imported.
        undo?.removeAllActions(withTarget:self)
        selectedProfileID=nil
        self.profiles=profiles
        self.defaultLayout=defaultLayout
        persistLayout()
        persistProfiles()
        tracker.syncPreview()
    }

    var gestureProfile:AppProfile? {
        profiles.resolve(foreground:foregroundID,editing:selectedProfileID,mapFocused:owner?.mapFocused == true)
    }
    func updateForeground(_ app:NSRunningApplication?) {
        guard let app,app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {return}
        let id=app.bundleIdentifier
        guard foregroundID != id else {return}
        tracker.cancelForModeChange()
        foregroundID=id
    }
    @objc private func activated(_ note:Notification) {
        updateForeground(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
    }
    func launch(_ target:Destination) {
        guard !practice else {return}
        guard let path = target.app else {perform(target.action);return}
        let original = URL(fileURLWithPath:path)
        var url:URL? = original
        if !FileManager.default.fileExists(atPath:path) || Bundle(url:original)?.bundleIdentifier != target.bundleID {
            url = target.bundleID.flatMap {NSWorkspace.shared.urlForApplication(withBundleIdentifier:$0)}
        }
        guard let url, url.pathExtension.lowercased()=="app" else {feedback("App not found. Assign it again.");return}
        bringForward(url)
    }
    private func bringForward(_ url: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at:url,configuration:config) { [weak self] app,error in
            Task { @MainActor in
                guard let app, error == nil else {self?.feedback("Could not open " + url.deletingPathExtension().lastPathComponent);return}
                if app.isHidden {app.unhide()}
                if !app.isActive { _ = app.activate(options:[.activateAllWindows]) }
            }
        }
    }
    @Published var volume:Float?
    @Published var brightness:Float?
    @Published var deviceWarning = ""
    func refreshDevices() {
        volume = Devices.volume
        brightness = Devices.brightness
    }
    @discardableResult func setLevel(_ amount:Float,volumeControl:Bool)->Bool {
        guard !practice else {return true}
        if let problem = writeLevel(amount,volumeControl:volumeControl) {feedback(problem);return false}
        return true
    }
    // Returns what went wrong, or nil after macOS accepted the level.
    func writeLevel(_ amount:Float,volumeControl:Bool)->String? {
        guard volumeControl ? Devices.setVolume(amount) : Devices.setBrightness(amount) else {
            return volumeControl ? "Volume unavailable on this output" : "Built-in brightness unavailable"
        }
        if volumeControl {
            volume = min(1,max(0,amount))
            // A new level is silent while the output is muted, so unmute it like the volume keys do.
            if amount > 0 && Devices.muted == true && !Devices.setMuted(false) {return "Volume changed · output is still muted"}
        } else {brightness = min(1,max(0.05,amount))}
        return nil
    }
    func feedback(_ message:String) {
        if tracker.padOpen {deviceWarning = message}
        else {tracker.flash(message)}
    }
    let tracker = Tracker()
    var active:Bool {activity != nil}
    var latest: Signal? {notices.first?.kind}
    func begin(_ model:Foldbar) {
        owner = model
        if defaults.data(forKey:Layout.key) == nil {persistLayout()}
        keys.start { [weak self] id in
            guard let self else {return}
            if id == 1 {self.owner?.toggle()} else {self.tracker.pad()}
        }
        changeKeys()
        tracker.engine = self
        tracker.enable(hold)
        // Resume a session once during an in-place upgrade.
        if let until = defaults.object(forKey:"upgradeAwake") as? Double {
            defaults.removeObject(forKey:"upgradeAwake")
            if until == -1 {keep(-1)}
            else if until > Date().timeIntervalSince1970 {
                keep(30); deadline=Date(timeIntervalSince1970:until); tick()
            }
        } else if startAwake {keep(defaultMinutes)}
        let events = NSWorkspace.shared.notificationCenter
        updateForeground(NSWorkspace.shared.frontmostApplication)
        events.addObserver(self,selector:#selector(activated(_:)),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        events.addObserver(self,selector:#selector(willSleep(_:)),name:NSWorkspace.willSleepNotification,object:nil)
        events.addObserver(self,selector:#selector(didWake(_:)),name:NSWorkspace.didWakeNotification,object:nil)
        listenForActivity(signalName)
    }
    func listenForActivity(_ channel:Notification.Name) {
        DistributedNotificationCenter.default().addObserver(self,selector:#selector(received(_:)),name:channel,object:nil,suspensionBehavior:.deliverImmediately)
    }
    func changeKeys() {
        let refused = keys.bind([(1,key1),(2,key2)])
        var notes = [String]()
        for (id,key) in refused {
            if let kept = keys.active[id] {
                if id == 1 {key1 = kept} else {key2 = kept}
                notes.append(key.rawValue+" unavailable. Still using "+kept.rawValue+".")
            } else {notes.append(key.rawValue+" unavailable. Retry or change shortcuts.")}
        }
        keyWarning = notes.joined(separator:" ")
        defaults.set(key1.rawValue,forKey:"barKey")
        defaults.set(key2.rawValue,forKey:"padKey")
    }
    @objc private func received(_ note:Notification) {
        guard jobs,let type=Signal.received(note.object as? String) else {return}
        add(type)
    }
    func add(_ kind:Signal, detail:String? = nil) {
        notices.insert(Notice(kind:kind,detail:detail),at:0)
        notices = Array(notices.prefix(20))
        owner?.render()
    }
    @objc func clear() {notices.removeAll(); owner?.render()}
    @objc private func willSleep(_ event:Notification) {
        sleeping=true
        onReminderDismiss?()
        tracker.suspendForSleep()
        if endOnSleep && active {keep(0)}
    }
    @objc private func didWake(_ event:Notification) {
        sleeping=false
        tick()
        updateForeground(NSWorkspace.shared.frontmostApplication)
        tracker.resumeFromSleep()
    }
    private func applyAssertion() {
        if let activity {ProcessInfo.processInfo.endActivity(activity)}
        var options:ProcessInfo.ActivityOptions = [.idleSystemSleepDisabled]
        if keepDisplay {options.insert(.idleDisplaySleepDisabled)}
        activity = ProcessInfo.processInfo.beginActivity(options:options,reason:"Foldbar Keep Awake")
    }
    func keep(_ minutes:Int) {
        guard minutes == 0 || AwakeTime.valid(minutes) else {return}
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        deadline = nil
        clock?.invalidate()
        clock = nil
        awakeText = "Off"
        if minutes != 0 {
            applyAssertion()
            if minutes > 0 {
                deadline = Date().addingTimeInterval(Double(minutes*60))
                tick()
                let t = Timer(timeInterval:1,repeats:true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                RunLoop.main.add(t,forMode:.common)
                clock=t
            } else { awakeText = "Until stopped" }
        }
        owner?.render()
    }
    func tick() {tick(now:Date())}
    func tick(now:Date) {
        guard let deadline,!sleeping else {return}
        let left = deadline.timeIntervalSince(now)
        if left <= 0 {
            keep(0)
            if endings {add(.awake)}
        } else {
            let sec = Int(ceil(left))
            awakeText = AwakeTime.remaining(sec) + " remaining"
            if let message=reminderSchedule.take(at:now) {
                add(.reminder,detail:"Keep Awake reminder · scheduled end "+deadline.formatted(date:.abbreviated,time:.standard))
                if reminder.banner {onReminder?(message)}
            }
        }
    }
    @objc func extendSession() {
        guard let deadline, active else {return}
        guard deadline.timeIntervalSinceNow>0 else {tick();return}
        self.deadline = deadline.addingTimeInterval(900)
        tick()
    }
    @objc func awakeMenu(_ item:NSMenuItem) {keep(item.tag)}
    @objc func padMenu() {tracker.pad()}

    private var captureTask:Process?
    private func captureArea() {
        guard captureTask == nil else {return}
        tracker.dismiss()
        owner?.closePanel()
        do {
            captureTask = try Process.run(URL(fileURLWithPath:"/usr/sbin/screencapture"),arguments:["-i","-s","-p","-J","selection"]) { [weak self] task in
                let status = task.terminationStatus
                Task { @MainActor in
                    self?.captureTask = nil
                    // Esc also returns a nonzero exit code.
                    if status != 0 && status != 1 {self?.feedback("Selection unavailable. Press ⇧⌘4 to capture an area.")}
                }
            }
        } catch { feedback("Press ⇧⌘4 to select a screenshot area.") }
    }
    func perform(_ action:Intent) {
        guard !practice else {return}
        deviceWarning = ""
        switch action {
        case .off: return
        case .capture: captureArea()
        case .chatWeb:
            if let page = URL(string:"https://chatgpt.com/"), !NSWorkspace.shared.open(page) {
                feedback("Could not open ChatGPT in your default browser.")
            }
        case .chat,.claude,.notes:
            guard let path = action.path else {return}
            bringForward(URL(fileURLWithPath:path))
        case .playPad: tracker.pad()
        case .icons: owner?.toggle()
        case .awake: keep(active ? 0 : defaultMinutes)
        case .playback:
            if !Devices.playPause() {feedback("No active media player responded")}
        case .mute:
            if !Devices.toggleMute() {feedback("Mute unavailable on this output")}
            refreshDevices()
        case .louder,.quieter:
            if let v = Devices.volume {setLevel(v + (action == .louder ? 0.0625 : -0.0625),volumeControl:true)}
            else {feedback("Volume unavailable on this output")}
        case .brighter,.dimmer:
            if let b = Devices.brightness {setLevel(b + (action == .brighter ? 0.0625 : -0.0625),volumeControl:false)}
            else {feedback("Built-in brightness unavailable")}
        default:
            guard let path = action.path else {return}
            let configuration = NSWorkspace.OpenConfiguration()
            if action == .desktop {configuration.arguments = ["1"]; configuration.createsNewApplicationInstance = true}
            NSWorkspace.shared.openApplication(at:URL(fileURLWithPath:path),configuration:configuration) { [weak self] _,error in
                if error != nil {Task { @MainActor in self?.feedback("Could not open " + action.rawValue) }}
            }
        }
    }
}
