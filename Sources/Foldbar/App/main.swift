import AppKit
import SwiftUI
import ServiceManagement

@MainActor final class BadgeView:NSView {
    override func hitTest(_ point:NSPoint)->NSView? {nil}
    var color:NSColor? {didSet{needsDisplay=true}}
    // Urgent events use a taller mark so the state doesn’t depend on color.
    var urgent=false {didSet{needsDisplay=true}}
    override func draw(_ rect:NSRect) {
        guard let color else {return}
        color.setFill()
        if urgent {
            NSBezierPath(roundedRect:NSRect(x:1.5,y:4,width:3,height:6),xRadius:1.5,yRadius:1.5).fill()
            NSBezierPath(ovalIn:NSRect(x:1.5,y:0,width:3,height:3)).fill()
        } else {NSBezierPath(ovalIn:NSRect(x:0,y:0,width:6,height:6)).fill()}
    }
}

@MainActor
final class Foldbar: NSObject, NSApplicationDelegate, ObservableObject, NSWindowDelegate, NSPopoverDelegate {
    let monitor=Monitor()
    let updates = UpdateWindow()
    private let dashboard=NSPopover()
    private let reminderBanner=ReminderBanner()
    private let badge=BadgeView(frame:.zero)
    private var statsStart:CGFloat = .infinity
    private var restoreFold=false
    private var restoreAttempts=0
    private var lastWidth:CGFloat = 0
    @objc func showStats() {
        dashboard.performClose(nil)
        page=5
        showPanel()
    }
    private var dashboardClosed:TimeInterval = 0
    func popoverDidClose(_ notification:Notification) {
        monitor.details=false
        dashboardClosed=ProcessInfo.processInfo.systemUptime
    }
    @objc func openDashboard() {
        if dashboard.isShown {dashboard.performClose(nil);return}
        // The click that dismisses the dashboard also reaches the readings. Don’t reopen it.
        if NSApp.currentEvent?.type == .leftMouseUp,ProcessInfo.processInfo.systemUptime-dashboardClosed<0.3 {return}
        guard let button=arrow.button else {return}
        if dashboard.contentViewController == nil {
            dashboard.behavior = .transient
            dashboard.animates=false
            dashboard.delegate=self
            dashboard.contentViewController=NSHostingController(rootView:Dashboard(meter:monitor,configure:{ [weak self] in self?.showStats() },activity:{ [weak self] in
                self?.dashboard.performClose(nil)
                NSWorkspace.shared.open(URL(fileURLWithPath:"/System/Applications/Utilities/Activity Monitor.app"))
            }))
        }
        monitor.details=true
        NSApp.activate(ignoringOtherApps:true)
        if page==5, let view=panel?.contentView, panel?.isKeyWindow==true,
           NSApp.currentEvent?.window === panel {
            let anchor=NSRect(x:view.bounds.width-120,y:view.isFlipped ? 60 : view.bounds.height-70,width:90,height:20)
            dashboard.show(relativeTo:anchor,of:view,preferredEdge:.minY)
        } else {
            dashboard.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
        }
        if !dashboard.isShown {monitor.details=false}
    }
    let engine = Engine()
    // Settings uses these to guide the first fold and to explain a problem beside the diagram.
    // Earlier versions stored "folded" only after a successful fold.
    @Published private(set) var hasFolded = UserDefaults.standard.bool(forKey:"hasFolded") || UserDefaults.standard.object(forKey:"folded") != nil
    var arrangementIssue:String? {folded ? nil:problem(placement)}
    private static let sharesWidth=ProcessInfo.processInfo.operatingSystemVersion.majorVersion>=27
    static var compatibilityNotice:String? {
        sharesWidth ? "Foldbar doesn’t support macOS \(ProcessInfo.processInfo.operatingSystemVersion.majorVersion) yet. Folding is experimental here and trackpad gestures are off.":nil
    }
    @Published var page = 0 { didSet { engine.tracker.syncPreview();monitor.configuring = page==5 && panel?.isVisible==true } }
    var mapFocused:Bool {page == 4 && panel?.isKeyWindow == true}
    func windowDidBecomeKey(_ notification:Notification) {engine.tracker.syncPreview()}
    func windowDidResignKey(_ notification:Notification) {engine.tracker.pausePreview()}
    @objc func togglePractice() { engine.practice.toggle() }
    @objc func showActivity() {page = 3;showPanel()}
    @objc func showAwake() {page = 2;showPanel()}
    private var pointer = FoldState.Pointer()
    private var knownWindows = Set<Int>()
    private var postponed = 0
    // Set when macOS hides the arrow after an automatic fold. Prevents a loop of retries.
    private var automaticBlocked = false
    private var appearance: NSKeyValueObservation?
    private let defaults = UserDefaults.standard
    private var arrow: NSStatusItem!
    private var divider: NSStatusItem!
    private var spacers = [NSStatusItem]()
    private var panel: NSWindow?
    private var timer: Timer?
    private var menuOpen = false
    private let small: CGFloat = 6
    @Published private(set) var folded = false
    @Published var warning: String?
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var delay = UserDefaults.standard.integer(forKey: "delay") {
        didSet {
            defaults.set(delay, forKey:"delay")
            updateTimer()
        }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        arrow = NSStatusBar.system.statusItem(withLength: 15)
        arrow.autosaveName = "Arrow"
        if Self.sharesWidth {
            for i in 0..<FoldState.spacerCount {
                let item = NSStatusBar.system.statusItem(withLength:0)
                item.autosaveName = "Spacer\(i)"
                item.isVisible = false
                spacers.append(item)
            }
        }
        divider = NSStatusBar.system.statusItem(withLength: small)
        divider.autosaveName = "Divider"
        for item in [arrow!, divider!] {
            item.isVisible = true
            item.button?.target = self
            item.button?.action = #selector(clicked(_:))
            item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        arrow.button?.addSubview(badge)
        arrow.button?.setAccessibilityCustomActions([
            NSAccessibilityCustomAction(name:"Show Foldbar menu",target:self,selector:#selector(accessibilityMenu)),
            NSAccessibilityCustomAction(name:"Open System Stats dashboard",target:self,selector:#selector(accessibilityDashboard)),
            NSAccessibilityCustomAction(name:"Foldbar Settings",target:self,selector:#selector(accessibilitySettings))
        ])
        // A wallpaper or theme change can switch the bar between light and dark between samples.
        appearance=arrow.button?.observe(\.effectiveAppearance) { [weak self] _,_ in
            Task { @MainActor in self?.drawBar() }
        }
        monitor.redraw={ [weak self] in self?.drawBar() }
        configureBarFit()
        rememberWindows()
        monitor.onAlert = { [weak self] message,critical in
            self?.engine.add(critical ? .critical:.warning,detail:message)
        }
        engine.onReminder={ [weak self] message in
            guard let self else {return}
            self.reminderBanner.present(message:message,engine:self.engine)
        }
        engine.onReminderPreview={ [weak self] in
            guard let self else {return}
            self.reminderBanner.present(message:"Keep Awake ending soon",engine:self.engine,preview:true)
        }
        engine.onReminderDismiss={ [weak self] in self?.reminderBanner.dismiss() }
        engine.begin(self)
        monitor.start()
        updates.checker.schedule()
        render()
        updateTimer()
        if !defaults.bool(forKey:"started") {
            showPanel()
        } else if defaults.bool(forKey:"folded") {
            restoreFold=true
            restoreAfterLaunch()
        } else {
            updateTimer()
        }
    }
    // Right after login macOS can take a few seconds to place the items.
    private func restoreAfterLaunch() {
        DispatchQueue.main.asyncAfter(deadline:.now()+(restoreAttempts==0 ? 0.65:1.5)) { [weak self] in
            guard let self,self.restoreFold,self.panel?.isVisible != true else {return}
            if self.placement == .ready {self.setFolded(true,automatic:true);return}
            self.restoreAttempts+=1
            if self.restoreAttempts<8 {self.restoreAfterLaunch()}
            else {self.setFolded(true,automatic:true)}
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showPanel()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        reminderBanner.dismiss()
        engine.tracker.pausePreview()
        if engine.active {engine.keep(0)}
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        login = SMAppService.mainApp.status == .enabled
    }
    func windowWillClose(_ notification: Notification) {
        engine.tracker.pausePreview()
        monitor.configuring=false
        defaults.set(true, forKey:"started")
        if restoreFold {DispatchQueue.main.async { [weak self] in
            if let self,self.restoreFold,self.panel?.isVisible != true {self.setFolded(true,automatic:true)}
        }}
        updateTimer()
    }
    func closePanel() { panel?.close() }
    @Published var libraryOpen=false
    func showLibrary() {page=4;libraryOpen=true}
    @objc func showMap() { page = 4;showPanel() }
    @objc func showPanel() {
        if panel == nil {
            let content = NSHostingView(rootView: SettingsView(model:self,engine:engine))
            content.sizingOptions = [.minSize]
            let room = (arrow?.button?.window?.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width:942,height:700)
            let size = NSSize(width:min(942,room.width),height:min(700,room.height))
            let window = NSWindow(contentRect: NSRect(origin:.zero, size:size),
                                  styleMask:[.titled,.closable,.resizable,.fullSizeContentView], backing:.buffered, defer:false)
            window.title = "Foldbar"
            window.titlebarAppearsTransparent = true
            let appItem = NSMenuItem()
            let appMenu = NSMenu()
            appMenu.addItem(withTitle:"Quit Foldbar",action:#selector(quit),keyEquivalent:"q").target = self
            appItem.submenu = appMenu
            let fileItem = NSMenuItem()
            let file = NSMenu(title:"File")
            file.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
            fileItem.submenu = file
            let edit = NSMenuItem()
            let menu = NSMenu()
            menu.addItem(appItem)
            menu.addItem(fileItem)
            menu.addItem(edit)
            let options = NSMenu(title:"Edit")
            options.addItem(withTitle:"Undo",action:Selector(("undo:")),keyEquivalent:"z")
            options.addItem(withTitle:"Redo",action:Selector(("redo:")),keyEquivalent:"Z")
            options.addItem(.separator())
            for (label,command,key) in [("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
                options.addItem(withTitle:label,action:Selector(command),keyEquivalent:key)
            }
            edit.submenu = options
            NSApp.mainMenu = menu
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            window.contentView = content
            window.setContentSize(size)
            window.delegate = self
            window.center()
            panel = window
        }
        NSApp.activate(ignoringOtherApps:true)
        panel?.makeKeyAndOrderFront(nil)
        monitor.configuring = page==5
        engine.tracker.syncPreview()
    }
    @objc func snoozeStatAlerts(_ item:NSMenuItem) {
        guard let raw=item.representedObject as? String,let preset=SnoozePreset(rawValue:raw) else {return}
        monitor.snoozeAlerts(preset)
    }
    @objc func resumeStatAlerts() {monitor.resumeAlerts()}
    func snoozeMenu()->NSMenuItem {
        let paused=monitor.isSnoozed
        let title=paused ? "Stat alerts paused · "+monitor.snoozeSummary:"Snooze stat alerts"
        let parent=NSMenuItem(title:title,action:nil,keyEquivalent:"")
        let menu=NSMenu()
        if paused {
            menu.addItem(withTitle:"Resume stat alerts",action:#selector(resumeStatAlerts),keyEquivalent:"").target=self
            menu.addItem(.separator())
        }
        let preferred=monitor.snooze.preferred
        for preset in [preferred]+SnoozePreset.allCases.filter({$0 != preferred}) {
            let label=monitor.snooze.label(preset)
            let item=menu.addItem(withTitle:label,action:#selector(snoozeStatAlerts(_:)),keyEquivalent:"")
            item.representedObject=preset.rawValue
            item.target=self
            if preset==preferred {menu.addItem(.separator())}
        }
        menu.addItem(.separator())
        menu.addItem(withTitle:"Activity & snooze settings…",action:#selector(showActivity),keyEquivalent:"").target=self
        parent.submenu=menu
        return parent
    }
    @objc func clicked(_ sender: NSStatusBarButton) {
        if sender === divider.button && folded { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu(sender)
        } else if sender === divider.button {
            page = 0
            showPanel()
        } else if let event,event.type == .leftMouseUp,sender.convert(event.locationInWindow,from:nil).x >= statsStart {
            openDashboard()
        } else {
            toggle()
        }
    }
    @objc private func accessibilityMenu()->Bool {
        guard let button=arrow.button else {return false}
        // Let the accessibility request finish before the menu starts tracking.
        DispatchQueue.main.async {self.showMenu(button)}
        return true
    }
    @objc private func accessibilityDashboard()->Bool {openDashboard();return true}
    @objc private func accessibilitySettings()->Bool {showPanel();return true}
    private func showMenu(_ sender:NSStatusBarButton) {
            let menu = NSMenu()
            menu.addItem(withTitle:folded ? "Show icons" : "Hide icons",action:#selector(toggleFromMenu),keyEquivalent:"").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle:"System Stats…",action:#selector(showStats),keyEquivalent:"").target = self
            menu.addItem(withTitle:"Open dashboard",action:#selector(openDashboard),keyEquivalent:"").target = self
            menu.addItem(withTitle:"Trackpad Map…",action:#selector(showMap),keyEquivalent:"").target = self
            menu.addItem(withTitle:engine.practice ? "End Practice · Go Live" : "Start Practice",action:#selector(togglePractice),keyEquivalent:"").target = self
            menu.addItem(.separator())
            menu.addItem(snoozeMenu())
            menu.addItem(withTitle:"View activity…",action:#selector(showActivity),keyEquivalent:"").target = self
            if engine.latest != nil {
                for item in engine.notices.prefix(4) {
                    menu.addItem(withTitle:item.title + "  ·  " + item.date.formatted(date:.omitted,time:.shortened),action:nil,keyEquivalent:"")
                }
                menu.addItem(withTitle:"Clear activity",action:#selector(Engine.clear),keyEquivalent:"").target = engine
                menu.addItem(.separator())
            }
            let keep = NSMenuItem(title:engine.active ? "Keep Awake · " + engine.awakeText : "Keep Awake", action:nil,keyEquivalent:"")
            let options = NSMenu()
            func addDuration(_ minutes:Int, _ label:String) {
                let item = options.addItem(withTitle:label,action:#selector(Engine.awakeMenu(_:)),keyEquivalent:"")
                item.target = engine
                item.tag = minutes
            }
            if engine.active {
                addDuration(0,"End session")
                if engine.deadline != nil {
                    options.addItem(withTitle:"Add 15 minutes",action:#selector(Engine.extendSession),keyEquivalent:"").target = engine
                }
            } else {addDuration(engine.defaultMinutes,"Start · " + AwakeTime.name(engine.defaultMinutes))}
            options.addItem(.separator())
            for n in AwakeTime.presets {addDuration(n,AwakeTime.name(n))}
            options.addItem(.separator())
            let reminderTitle="Reminder · "+engine.reminder.label+"…"
            options.addItem(withTitle:reminderTitle,action:#selector(showAwake),keyEquivalent:"").target=self
            options.addItem(withTitle:"Custom duration & settings…",action:#selector(showAwake),keyEquivalent:"").target = self
            keep.submenu = options
            menu.addItem(keep)
            menu.addItem(withTitle:"Draw a gesture…",action:#selector(Engine.padMenu),keyEquivalent:"").target = engine
            menu.addItem(.separator())
            if let release = updates.checker.available {
                menu.addItem(withTitle: "Foldbar \(release.number) available…", action: #selector(UpdateWindow.show), keyEquivalent: "").target = updates
            }
            menu.addItem(withTitle: "Check for Updates…", action: #selector(UpdateWindow.checkNow), keyEquivalent: "").target = updates
            for (label,action) in [("Foldbar Settings…",#selector(showPanel)),
                                   ("macOS Menu Bar Settings…",#selector(systemSettings)),
                                   ("Quit Foldbar",#selector(quit))] {
                if label == "Quit Foldbar" { menu.addItem(.separator()) }
                let item = menu.addItem(withTitle:label,action:action,keyEquivalent:"")
                item.target = self
            }
            menuOpen = true
            menu.popUp(positioning:nil,at:NSPoint(x:0,y:sender.bounds.height+3),in:sender)
            menuOpen = false
            pointer.restartCountdown()
    }
    // A click or shortcut during a hover preview keeps the icons open.
    @objc func toggle() {
        if !folded,pointer.pin() {
            defaults.set(false,forKey:"folded")
            updateTimer()
            return
        }
        setFolded(!folded)
    }
    // The menu and Settings name the exact action, so they never keep a preview open instead.
    @objc func toggleFromMenu() { setFolded(!folded) }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func systemSettings() {
        if !NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!) {
            page = 0
            warning = "Choose Menu Bar in System Settings."
            showPanel()
        }
    }
    func changeLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled { try service.register() } else { try service.unregister() }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            warning = nil
        } catch {
            let alert = NSAlert(error:error)
            alert.runModal()
        }
        login = service.status == .enabled
    }
    private var barCheck:DispatchWorkItem?
    private var rejectedWidth:CGFloat?
    private var lastBudget:CGFloat?
    private var resolvedFit:BarFit = .full
    func configureBarFit() {
        let center=NotificationCenter.default
        center.addObserver(self,selector:#selector(barGeometryChanged(_:)),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        for event in [NSWindow.didMoveNotification,NSWindow.didChangeScreenNotification] {
            center.addObserver(self,selector:#selector(barGeometryChanged(_:)),name:event,object:nil)
        }
        scheduleBarCheck()
    }
    @objc private func barGeometryChanged(_ event:Notification) {
        if event.name != NSApplication.didChangeScreenParametersNotification {
            guard let source=event.object as? NSWindow else {return}
            // The divider notice and Setup Check follow the real positions.
            if panel?.isVisible == true,source === arrow.button?.window || source === divider.button?.window {objectWillChange.send()}
            guard source === arrow.button?.window else {return}
        }
        if event.name != NSWindow.didMoveNotification {rejectedWidth=nil;lastBudget=nil}
        scheduleBarCheck()
        if event.name == NSApplication.didChangeScreenParametersNotification {
            automaticBlocked=false
            if folded {render();recoverIfHidden(automatic:true)} else {updateTimer()}
        }
    }
    private func scheduleBarCheck() {
        barCheck?.cancel()
        let check=DispatchWorkItem { [weak self] in
            guard let self,self.monitor.options.enabled else {return}
            self.drawBar()
        }
        barCheck=check
        DispatchQueue.main.asyncAfter(deadline:.now()+0.24,execute:check)
    }
    private func barBudget(_ button:NSStatusBarButton,requested:CGFloat)->CGFloat {
        if requested != lastWidth {lastWidth=requested;rejectedWidth=nil}
        guard let frame=button.window?.frame,!frame.isEmpty else {return 0}
        let match=FoldState.screen(for:frame,in:NSScreen.screens.map(\.frame))
        let screen=NSScreen.screens.first {$0.frame==match}
        if let screen,let available=BarFit.budget(frame:frame,screen:screen.frame,
                                                 rightArea:screen.auxiliaryTopRightArea,currentWidth:arrow.length) {
            if let previous=lastBudget,available>previous+8 {rejectedWidth=nil}
            lastBudget=available
            return min(available,rejectedWidth ?? .infinity)
        }
        // AppKit can put a crowded item entirely off screen. Step down once at
        // each width and remember the refusal until room or the display changes.
        if arrow.length>15 {rejectedWidth=arrow.length-1}
        return rejectedWidth ?? 0
    }
    func drawBar() {
        guard let button=arrow?.button else {return}
        let label = folded ? "Show icons" : "Hide icons"
        let detail = [engine.practice ? "Practice" : nil, engine.notices.first?.title,engine.active ? "Keep Awake on" : nil].compactMap {$0}.joined(separator:" · ")
        let light = monitor.ink.contrast == .auto ? button.effectiveAppearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua : monitor.ink.contrast == .light
        let full = monitor.options.enabled ? monitor.image(light:light):nil
        let stats:NSImage?
        if let full {
            let requested=full.size.width+23
            let budget=barBudget(button,requested:requested)
            if BarFit.fitsFull(requested,available:budget) {
                resolvedFit = .full
                stats=full
            } else {
                let compact=monitor.image(compact:true,light:light)
                resolvedFit=BarFit.pick(available:budget,full:.infinity,compact:compact.size.width+23)
                stats=resolvedFit == .compact ? compact:nil
            }
        } else {
            resolvedFit = .full
            lastWidth=0
            stats=nil
        }
        let width:CGFloat = stats.map{$0.size.width+23} ?? 15
        let right = !folded
        let template = stats?.isTemplate ?? true
        let base:NSColor = light && !template ? .white:.black
        let image = NSImage(size:NSSize(width:width,height:22),flipped:false) { _ in
            let path=NSBezierPath()
            path.move(to:NSPoint(x:right ? 3 : 8,y:6))
            path.line(to:NSPoint(x:right ? 8 : 3,y:11))
            path.line(to:NSPoint(x:right ? 3 : 8,y:16))
            path.lineWidth=2.2; path.lineCapStyle = .round; path.lineJoinStyle = .round
            base.setStroke();path.stroke()
            if let stats {
                base.withAlphaComponent(0.3).setFill()
                NSBezierPath(rect:NSRect(x:17,y:4,width:0.75,height:14)).fill()
                stats.draw(at:NSPoint(x:23,y:0),from:.zero,operation:.sourceOver,fraction:1)
            }
            return true
        }
        image.isTemplate=template
        if arrow.length != width {
            arrow.length=width
            scheduleBarCheck()
        }
        if monitor.fit != resolvedFit {
            DispatchQueue.main.async { [weak self] in
                guard let self,self.monitor.fit != self.resolvedFit else {return}
                self.monitor.fit=self.resolvedFit
            }
        }
        button.image = image
        button.imageScaling = .scaleNone
        let pad = max(0,(button.bounds.width-width)/2)
        statsStart = stats == nil ? .infinity : pad+18
        badge.frame=NSRect(x:pad+9,y:button.bounds.midY+(engine.latest?.isUrgent == true ? 0:2),width:6,height:10)
        badge.urgent=engine.latest?.isUrgent == true
        badge.color=detail.isEmpty ? nil : engine.latest?.isUrgent == true ? .systemRed : engine.latest != nil ? .systemOrange : engine.practice ? .systemBlue : .systemGreen
        let snoozeNote=monitor.isSnoozed ? "\nStat alerts paused · "+monitor.snoozeSummary : ""
        let tip=label + (detail.isEmpty ? "" : " · "+detail) + (stats == nil ? (resolvedFit == .arrow ? "\n"+monitor.summary+"\nRight-click for the dashboard":"") : "\n"+monitor.summary+"\nClick the readings for System Stats") + snoozeNote + " · Right-click for options"
        button.toolTip=tip
        button.setAccessibilityLabel("Foldbar · "+label)
        button.setAccessibilityValue([detail,stats == nil && resolvedFit != .arrow ? "":monitor.summary,snoozeNote.trimmingCharacters(in:.newlines)].filter{!$0.isEmpty}.joined(separator:" · "))
    }
    func render() {
        drawBar()
        let line = NSImage(size: NSSize(width: 6, height: 17), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 2, y: 0, width: 2, height: 17), xRadius: 1, yRadius: 1).fill()
            return true
        }
        line.isTemplate = true
        divider.button?.image = folded ? nil : line
        divider.button?.isEnabled = !folded
        divider.button?.toolTip = folded ? nil : "Hold left ⌘ and drag icons to my left to group them"
        divider.button?.setAccessibilityLabel("Foldbar divider")
        let widths = FoldState.widths(screens:NSScreen.screens.map {$0.frame.width},sharesWidth:Self.sharesWidth)
        for (i,item) in spacers.enumerated() {
            let used = folded && i<widths.spacers.count
            item.length = used ? widths.spacers[i] : 0
            item.isVisible = used
        }
        divider.length = folded ? widths.divider : small
    }
    private var placement:FoldState.Placement {
        FoldState.placement(arrow:arrow?.button?.window?.frame,divider:divider?.button?.window?.frame,screens:NSScreen.screens.map(\.frame))
    }
    private func problem(_ place:FoldState.Placement)->String? {
        place.issue(otherCopy:place == .lost && NSWorkspace.shared.runningApplications.contains {
            $0.localizedName == "Foldbar" && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
        })
    }
    // Only a person’s own action may open Settings. Timers and launch leave a quiet warning.
    private func explain(_ message:String,automatic:Bool) {
        warning = message
        guard !automatic else {return}
        page = 0
        showPanel()
    }
    func setFolded(_ value: Bool, automatic:Bool = false) {
        restoreFold=false
        if value && !folded {
            let now = placement
            guard now == .ready else {
                updateTimer()
                // A full-screen app can move the bar away. Nothing folded, so just try again later.
                if automatic {pointer.restartCountdown()}
                if !automatic || now == .reversed {
                    explain(problem(now) ?? "macOS is still arranging the menu bar. Try again in a moment.",automatic:automatic)
                }
                return
            }
        }
        warning = nil
        if !value {rememberWindows()}
        let under = value && arrow.button?.window?.frame.contains(NSEvent.mouseLocation) == true
        pointer.reset(mustLeave:under)
        folded = value
        defaults.set(value,forKey:"folded")
        render()
        updateTimer()
        if value {recoverIfHidden(automatic:automatic)}
    }
    // Recover if macOS hid the arrow along with the grouped items.
    private func recoverIfHidden(automatic:Bool) {
        DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { [weak self] in
            guard let self, self.folded, let rect = self.arrow.button?.window?.frame, !rect.isEmpty else { return }
            let screens = NSScreen.screens.map(\.frame)
            guard !screens.isEmpty else { return }
            guard FoldState.screen(for:rect,in:screens) != nil else {
                self.setFolded(false)
                self.automaticBlocked = true
                self.updateTimer()
                self.explain("Move the arrow farther right and try again.",automatic:automatic)
                return
            }
            self.automaticBlocked = false
            if !self.hasFolded {
                self.hasFolded = true
                self.defaults.set(true,forKey:"hasFolded")
            }
        }
    }
    func updateTimer() {
        timer?.invalidate()
        timer = nil
        guard folded ? engine.hover : (!automaticBlocked && (delay > 0 || pointer.previewing)) else { return }
        let t = Timer(timeInterval:folded ? 0.12 : 0.35,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPointer() }
        }
        t.tolerance = 0.025
        RunLoop.main.add(t,forMode:.common)
        timer = t
    }
    // Window numbers, layers and bounds need no permission. Titles are never read.
    private static func windows()->[FoldState.Window] {
        let own = Int(ProcessInfo.processInfo.processIdentifier)
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] ?? []
        return list.compactMap { info in
            guard info[kCGWindowOwnerPID as String] as? Int != own,
                  let id = info[kCGWindowNumber as String] as? Int,let layer = info[kCGWindowLayer as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation:bounds) else {return nil}
            return .init(id:id,layer:layer,frame:frame)
        }
    }
    private func rememberWindows() {
        knownWindows = Set(Self.windows().map(\.id))
        postponed = 0
    }
    private func otherMenuOpen()->Bool {
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        return FoldState.menuOpen(Self.windows(),since:knownWindows,bars:NSScreen.screens.map {
            .init(top:top-$0.frame.maxY,height:max(24,$0.safeAreaInsets.top,$0.frame.maxY-$0.visibleFrame.maxY))
        })
    }
    private func checkPointer() {
        let p = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        let busy = menuOpen || dashboard.isShown || panel?.isVisible == true || engine.tracker.padOpen || NSEvent.pressedMouseButtons != 0 || NSEvent.modifierFlags.contains(.command)
        let area = arrow.button?.window?.frame ?? .zero
        let overBar = NSScreen.screens.contains { screen in
            screen.frame.contains(p) && p.y >= screen.frame.maxY - max(26,screen.safeAreaInsets.top,NSStatusBar.system.thickness) - 5
        }
        switch pointer.step(now:now,folded:folded,overArrow:area.contains(p) && p.x-area.minX < statsStart,overBar:overBar,busy:busy,delay:delay) {
        case .reveal:
            setFolded(false)
            pointer.reset(previewing:true)
            defaults.set(true,forKey:"folded")
            updateTimer()
        case .fold:
            if otherMenuOpen() {
                pointer.postpone(now:now,by:1,delay:delay)
                postponed += 1
                // Nobody keeps a menu open this long. Treat it as a permanent overlay.
                if postponed >= FoldState.longestMenu {rememberWindows()}
            } else {setFolded(true,automatic:true)}
        case nil: break
        }
    }
}

#if FOLDBAR_TESTS
ActivityTests.run()
#else
if CommandLine.arguments.count == 3 && CommandLine.arguments[1] == "--signal" {
    let token=CommandLine.arguments[2]
    guard Signal.external[token] != nil else {exit(64)}
    guard NSRunningApplication.runningApplications(withBundleIdentifier:"io.github.CassioRoos.Foldbar").contains(where:{$0.processIdentifier != ProcessInfo.processInfo.processIdentifier}) else {exit(69)}
    DistributedNotificationCenter.default().postNotificationName(signalName,object:token,userInfo:nil,deliverImmediately:true)
    exit(0)
}

let application = NSApplication.shared
let delegate = Foldbar()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
#endif
