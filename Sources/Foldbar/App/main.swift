import AppKit
import SwiftUI
import ServiceManagement

@MainActor final class BadgeView:NSView {
    override func hitTest(_ point:NSPoint)->NSView? {nil}
    var color:NSColor? {didSet{needsDisplay=true}}
    override func draw(_ rect:NSRect) {
        guard let color else {return}
        color.setFill()
        NSBezierPath(ovalIn:NSRect(x:0,y:0,width:6,height:6)).fill()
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
    private var lastWidth:CGFloat = 0
    @objc func showStats() {
        dashboard.performClose(nil)
        page=5
        showPanel()
    }
    func popoverDidClose(_ notification:Notification) {monitor.details=false}
    @objc func openDashboard() {
        if dashboard.isShown {dashboard.performClose(nil);return}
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
    @Published var page = 4 { didSet { engine.tracker.syncPreview();monitor.configuring = page==5 && panel?.isVisible==true } }
    var mapFocused:Bool {page == 4 && panel?.isKeyWindow == true}
    func windowDidBecomeKey(_ notification:Notification) {engine.tracker.syncPreview()}
    func windowDidResignKey(_ notification:Notification) {engine.tracker.pausePreview()}
    @objc func togglePractice() { engine.practice.toggle() }
    @objc func showActivity() {page = 3;showPanel()}
    @objc func showAwake() {page = 2;showPanel()}
    private var hoverStart: TimeInterval?
    private var requireExit = false
    private var temporaryReveal = false
    private let defaults = UserDefaults.standard
    private var arrow: NSStatusItem!
    private var divider: NSStatusItem!
    private var panel: NSWindow?
    private var timer: Timer?
    private var awaySince: TimeInterval?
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
        divider = NSStatusBar.system.statusItem(withLength: small)
        divider.autosaveName = "Divider"
        for item in [arrow!, divider!] {
            item.isVisible = true
            item.button?.target = self
            item.button?.action = #selector(clicked(_:))
            item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        arrow.button?.addSubview(badge)
        monitor.redraw={ [weak self] in self?.drawBar() }
        configureBarFit()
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak self] in
                guard let self,self.restoreFold,self.panel?.isVisible != true else {return}
                self.setFolded(true)
            }
        } else {
            updateTimer()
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
            if let self,self.restoreFold,self.panel?.isVisible != true {self.setFolded(true)}
        }}
        awaySince = nil
    }
    func closePanel() { panel?.close() }
    @Published var libraryOpen=false
    func showLibrary() {page=4;libraryOpen=true}
    @objc func showMap() { page = 4;showPanel() }
    @objc func showPanel() {
        if panel == nil {
            let content = NSHostingView(rootView: SettingsView(model:self,engine:engine))
            let window = NSWindow(contentRect: NSRect(origin:.zero, size:content.fittingSize),
                                  styleMask:[.titled,.closable,.fullSizeContentView], backing:.buffered, defer:false)
            window.title = "Foldbar"
            window.titlebarAppearsTransparent = true
            let edit = NSMenuItem()
            let menu = NSMenu()
            menu.addItem(edit)
            let options = NSMenu(title:"Edit")
            for (label,command,key) in [("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
                options.addItem(withTitle:label,action:Selector(command),keyEquivalent:key)
            }
            edit.submenu = options
            NSApp.mainMenu = menu
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            window.contentView = content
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
            let menu = NSMenu()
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
            for (label,action) in [(folded ? "Show icons" : "Hide icons",#selector(toggle)),
                                   ("Foldbar Settings…",#selector(showPanel)),
                                   ("Menu Bar Settings…",#selector(systemSettings)),
                                   ("Quit Foldbar",#selector(quit))] {
                if label == "Quit Foldbar" { menu.addItem(.separator()) }
                let item = menu.addItem(withTitle:label,action:action,keyEquivalent:"")
                item.target = self
            }
            menuOpen = true
            menu.popUp(positioning:nil,at:NSPoint(x:0,y:sender.bounds.height+3),in:sender)
            menuOpen = false
            awaySince = nil
        } else if sender === divider.button {
            showPanel()
        } else if let event,event.type == .leftMouseUp,sender.convert(event.locationInWindow,from:nil).x >= statsStart {
            openDashboard()
        } else {
            toggle()
        }
    }
    @objc func toggle() { setFolded(!folded) }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func systemSettings() {
        if !NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!) {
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
            guard let source=event.object as? NSWindow,source === arrow.button?.window else {return}
        }
        if event.name != NSWindow.didMoveNotification {rejectedWidth=nil;lastBudget=nil}
        scheduleBarCheck()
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
        // Permit the menu-bar window to slide just above the screen during auto-hide.
        let screen=NSScreen.screens.filter {screen in
            frame.maxX>screen.frame.minX && frame.maxX<=screen.frame.maxX+1 &&
            abs(frame.midY-screen.frame.maxY)<=max(80,frame.height*2)
        }.min {abs(frame.midY-$0.frame.maxY)<abs(frame.midY-$1.frame.maxY)}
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
            if requested<=budget {
                resolvedFit = .full
                stats=full
            } else {
                let compact=monitor.image(compact:true,light:light)
                resolvedFit=BarFit.pick(available:budget,full:requested,compact:compact.size.width+23)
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
        badge.frame=NSRect(x:pad+9,y:button.bounds.midY+2,width:6,height:6)
        badge.color=detail.isEmpty ? nil : engine.latest?.isUrgent == true ? .systemRed : engine.latest != nil ? .systemOrange : engine.practice ? .systemBlue : .systemGreen
        let snoozeNote=monitor.isSnoozed ? "\nStat alerts paused · "+monitor.snoozeSummary : ""
        let tip=label + (detail.isEmpty ? "" : " · "+detail) + (stats == nil ? (resolvedFit == .arrow ? "\n"+monitor.summary+"\nRight-click for the dashboard":"") : "\n"+monitor.summary+"\nClick the readings for System Stats") + snoozeNote + " · Right-click for options"
        button.toolTip=tip
        button.setAccessibilityLabel("Foldbar — "+tip)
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
        divider.button?.toolTip = folded ? nil : "⌘-drag icons to my left to group them"
        divider.button?.setAccessibilityLabel("Foldbar divider")
        let width = NSScreen.screens.map { $0.frame.width }.max() ?? 5000
        divider.length = folded ? max(10000, width*2+100) : small
    }
    func setFolded(_ value: Bool) {
        restoreFold=false
        if value && !folded {
            guard let a = arrow.button?.window?.frame, let d = divider.button?.window?.frame,
                  d.midX < a.midX, NSScreen.screens.contains(where: { $0.frame.contains(NSPoint(x:a.midX,y:a.midY)) }) else {
                timer?.invalidate()
                warning = "Keep the divider to the left of the arrow and both in view."
                showPanel()
                return
            }
        }
        warning = nil
        if value, let r = arrow.button?.window?.frame {
            requireExit = r.contains(NSEvent.mouseLocation)
        }
        temporaryReveal = false
        folded = value
        defaults.set(value,forKey:"folded")
        render()
        updateTimer()
        // Recover if macOS hid the arrow along with the grouped items.
        if value {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { [weak self] in
                guard let self, self.folded, let rect = self.arrow.button?.window?.frame else { return }
                if !NSScreen.screens.contains(where: { $0.frame.contains(NSPoint(x:rect.midX,y:rect.midY)) }) {
                    self.setFolded(false)
                    self.warning = "Move the arrow farther right and try again."
                    self.showPanel()
                }
            }
        }
    }
    func updateTimer() {
        timer?.invalidate()
        timer = nil
        awaySince = nil; hoverStart = nil
        guard folded ? engine.hover : (delay > 0 || temporaryReveal) else { return }
        let t = Timer(timeInterval:folded ? 0.12 : 0.35,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPointer() }
        }
        t.tolerance = 0.025
        RunLoop.main.add(t,forMode:.common)
        timer = t
    }
    private func checkPointer() {
        let p = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        let busy = menuOpen || dashboard.isShown || panel?.isVisible == true || engine.tracker.padOpen || NSEvent.pressedMouseButtons != 0 || NSEvent.modifierFlags.contains(.command)
        if folded {
            guard let area=arrow.button?.window?.frame,area.contains(p),p.x-area.minX < statsStart else {hoverStart = nil;requireExit = false;return}
            if busy || requireExit {hoverStart = nil;return}
            if let start = hoverStart {
                if now-start > 0.36 {
                    setFolded(false)
                    temporaryReveal = true
                    defaults.set(true,forKey:"folded")
                    updateTimer()
                }
            } else {hoverStart = now}
            return
        }
        let overBar = NSScreen.screens.contains { screen in
            screen.frame.contains(p) && p.y >= screen.frame.maxY - max(26,screen.safeAreaInsets.top,NSStatusBar.system.thickness) - 5
        }
        if busy || overBar {awaySince = nil;return}
        if let start = awaySince {
            if now-start >= Double(delay > 0 ? delay : 5) {setFolded(true)}
        } else {awaySince = now}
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
