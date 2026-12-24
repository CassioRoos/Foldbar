import AppKit
import SwiftUI

struct StrokeView:View {
    let points:[CGPoint]
    var fit = false
    var width:CGFloat = 4
    var color:Color = .cyan
    var body: some View {
        Canvas { ctx,size in
            let p = fit ? Strokes.fit(points,within:size,padding:width+2) : points
            guard let start = p.first, let end = p.last else {return}
            var path = Path()
            path.move(to:start)
            for point in p.dropFirst() {path.addLine(to:point)}
            ctx.stroke(path,with:.color(color),style:.init(lineWidth:width,lineCap:.round,lineJoin:.round))
            let r = width*1.12
            ctx.fill(Path(ellipseIn:CGRect(x:end.x-r,y:end.y-r,width:2*r,height:2*r)),with:.color(.white))
        }
    }
}

struct DrawArea:View {
    var practice: Bool
    var finished: ([CGPoint]) -> Void
    @State private var points: [CGPoint] = []
    @State private var drew = false
    var body: some View {
        ZStack {
            Color(red:0.055,green:0.092,blue:0.16)
            Canvas { ctx, size in
                for x in stride(from:CGFloat(14),to:size.width,by:16) {
                    for y in stride(from:CGFloat(14),to:size.height,by:16) {
                        ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:1.8,height:1.8)),with:.color(.white.opacity(0.16)))
                    }
                }
            }
            if points.isEmpty {Text(practice ? "Click and drag to practice" : "Click and drag a shape").foregroundStyle(.white.opacity(0.75))}
            StrokeView(points:points)
        }.clipShape(RoundedRectangle(cornerRadius:14))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:1,coordinateSpace:.local)
            .onChanged { v in
                if !drew {drew = true;points = [v.startLocation]}
                if points.count < 2048 {points.append(v.location)}
            }
            .onEnded { v in
                points.append(v.location)
                drew = false
                finished(points)
            })
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Drawing area")
        .accessibilityHint(practice ? "Click and drag to draw a symbol." : "Click and drag to draw a symbol, or choose one from the Symbols menu.")
    }
}

@MainActor final class Trace:ObservableObject {
    @Published var inMap = false
    @Published var profileName = "Default"
    @Published var gesture: Interaction?
    @Published var message = ""
    @Published var physical = false
}
struct Overlay:View {
    @ObservedObject var trace:Trace
    @ObservedObject var engine:Engine
    var body:some View {
        VStack(spacing:9) {
            if trace.physical {
                Board(engine:engine,overrideLayout:trace.gesture?.layout,selected:trace.gesture?.zone,hud:true,pointer:trace.gesture?.last,trail:trace.gesture?.points ?? [],overlayText:"Draw a symbol")
                    .frame(width:488,height:282)
            } else if let line = trace.gesture?.points, line.count>1 {
                StrokeView(points:line,fit:true,width:5).frame(width:245,height:130)
            }
            HStack(spacing:8) {
                if trace.gesture != nil {
                    Text(trace.profileName).font(.caption.bold()).foregroundStyle(.cyan)
                        .lineLimit(1).frame(maxWidth:113).truncationMode(.middle)
                }
                Text(trace.message).font(.system(size:13,weight:.medium)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
            }
        }.padding(12).frame(width:520,height:335).background(Color(red:0.055,green:0.085,blue:0.16).opacity(0.965),in:RoundedRectangle(cornerRadius:22))
    }
}
struct PadContent: View {
    let tracker:Tracker
    @ObservedObject var engine:Engine
    let layout:Layout
    let profileName:String
    let profileID:String?
    @State private var message = "Drag a shape in the center or use the side strips."
    func run(_ target:Destination, label:String) {
        engine.deviceWarning = ""
        if engine.practice {message = "Practice · " + label + " → " + target.title;return}
        if target.empty {message = label + " is unassigned. Choose Edit Map to assign it."; return}
        if target.action == .playPad && target.app == nil {message = "Gesture Pad is already open.";return}
        if ![.louder,.quieter,.brighter,.dimmer,.playback,.mute].contains(target.action) {
            tracker.dismiss(returnFocus:target.app == nil && !target.action.opensApp)
        }
        engine.launch(target)
    }
    var body:some View {
        VStack(spacing:13) {
            HStack {
                Text("Gesture Pad").font(.title2.bold())
                Text(profileName).font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                ModePicker(engine:engine)
                Button("Edit Map…") { tracker.dismiss(returnFocus:false); engine.selectProfile(profileID); engine.owner?.showMap() }
                Button("Close") { tracker.dismiss() }.keyboardShortcut(.cancelAction)
            }
            Board(engine:engine,overrideLayout:layout,choose:{ z in
                if case .button(let i)=z { run(layout.buttons[i],label:Layout.name(i)) }
            },stroke:{ path in
                if let s = layout.match(path) {run(s.target,label:s.name)}
                else {message = "No match. Try a larger, clearer shape."}
            }).frame(height:344)
            HStack {
                Text(engine.deviceWarning.isEmpty ? message : engine.deviceWarning).font(.callout).foregroundStyle(.secondary)
                Spacer()
                // Symbols also work without drawing, from the keyboard or VoiceOver.
                Menu("Symbols") {
                    ForEach(layout.symbols) { s in
                        Button(s.name+" · "+s.target.title) {run(s.target,label:s.name)}
                    }
                }.fixedSize().accessibilityHint("Runs a symbol without drawing it.")
            }
        }.padding(20).frame(width:620)
            .onChange(of:engine.practice) { _,on in
                message = on ? "Practice · Actions are paused." : "Live · Your assignments are active."
            }
    }
}

@MainActor final class Tracker:NSObject,NSWindowDelegate {
    weak var engine:Engine?
    private var timer:Timer?
    private var gate = HoldGate()
    private var tracing = false
    let trace = Trace()
    let map = LiveMap()
    private var suspended=false
    private var healthCheck:DispatchWorkItem?
    private var attemptingRecovery=false
    private var holdingProfileID:String?
    // After a failed stream, holds use the pointer right away and try the trackpad again later.
    private var pointerUntil:TimeInterval = 0
    private var warned=false

    override init(){
        super.init()
        map.reconnect={ [weak self] in self?.reconnect() }
    }
    func suspendForSleep() {
        suspended=true
        cancelForModeChange()
        pausePreview()
        TouchSource.shared.reset()
    }
    func resumeFromSleep() {
        // A modifier already held through wake must be released before the next gesture.
        gate.block()
        pointerUntil=0
        suspended=false
        syncPreview()
    }
    private var previewRequested:Bool {
        !suspended && engine?.owner?.mapFocused==true && engine?.layout.physical==true
    }
    private func reconnect() {
        cancelForModeChange()
        pausePreview()
        pointerUntil=0
        TouchSource.shared.rebuild()
        syncPreview()
    }
    private func checkStream(after delay:TimeInterval) {
        healthCheck?.cancel()
        let check=DispatchWorkItem { [weak self] in
            guard let self,!self.suspended,self.hardware || self.map.listening else {return}
            if TouchSource.shared.live {
                self.attemptingRecovery=false
                self.pointerUntil=0
                self.checkStream(after:3)
            } else {self.streamFailed()}
        }
        healthCheck=check
        DispatchQueue.main.asyncAfter(deadline:.now()+delay,execute:check)
    }
    private func streamFailed(released:Bool=false) {
        // Nothing was drawn yet, so the same hold can continue with the pointer.
        if !released && tracing && hardware && trace.gesture?.zone == nil {
            hardware=false
            dropStream()
            usePointer()
            return
        }
        let wasDrawing=hardware
        if released {end(cancel:true)} else {cancelForModeChange()}
        dropStream()
        if wasDrawing && !warned {warned=true;flash("Trackpad unavailable · try Gesture Pad")}
    }
    private func dropStream() {
        healthCheck?.cancel()
        map.listen(false)
        TouchSource.shared.rebuild()
        pointerUntil=ProcessInfo.processInfo.systemUptime+60
        guard previewRequested else {return}
        if attemptingRecovery {
            map.issue="Trackpad unavailable"
            return
        }
        attemptingRecovery=true
        map.issue="Reconnecting…"
        let retry=DispatchWorkItem { [weak self] in self?.syncPreview() }
        healthCheck=retry
        DispatchQueue.main.asyncAfter(deadline:.now()+0.8,execute:retry)
    }
    // A Mac without a usable trackpad hears about it once. Later holds just use the pointer.
    private func usePointer() {
        trace.physical=false
        trace.inMap=false
        trace.message=(practice ? "Practice · " : "") + (warned ? "Pointer mode · draw, then release the key" : "Trackpad unavailable · draw with the pointer")
        warned=true
        present()
    }

    // One device callback feeds both the read-only map and deliberate holds.
    // Starting a hold advances the stream epoch to discard pre-hold frames.
    private func connect() -> Bool {
        let connected=TouchSource.shared.start { [weak self] contact in
            guard let self else {return}
            self.map.receive(contact)
            if self.tracing && self.hardware {self.accept(contact)}
        }
        if connected {checkStream(after:0.45)}
        return connected
    }
    func syncPreview() {
        guard previewRequested else {pausePreview();return}
        if !map.listening {
            guard connect() else {streamFailed();return}
            map.issue=nil
            map.listen(true)
        }
    }
    func pausePreview() {
        map.issue=nil
        attemptingRecovery=false
        if !hardware {healthCheck?.cancel()}
        guard map.listening else {return}
        map.listen(false)
        if trace.inMap {
            if tracing {gate.block(); abandon()}
            trace.inMap = false
        }
        if !hardware {TouchSource.shared.stop()}
    }
    private var hud: NSPanel?
    private var window: NSPanel?
    private var generation = 0
    private var practice = false
    private var hardware = false
    private var lastWrite:Double = 0
    private var pending:(Strip,Float)?
    private var writeProblem:String?
    // Set by the first level write of a stroke. A cancelled stroke also restores the mute.
    private var mutedBefore:Bool?
    // Checking the permission is slow, so ask once per hold and only when a scroll starts.
    private var scrollAllowed:Bool?
    private var previousApp:NSRunningApplication?
    var padOpen:Bool {window?.isVisible == true}
    func cancelForModeChange() {
        if gate.since != nil {gate.block()}
        if tracing {abandon()}
        generation += 1
        hud?.orderOut(nil)
        trace.gesture = nil
        trace.inMap = false
        pending = nil
    }
    func enable(_ on:Bool) {
        timer?.invalidate()
        gate.reset()
        if tracing {abandon()}
        if on {schedule(0.075)}
    }
    private func schedule(_ interval:Double) {
        timer?.invalidate()
        let t = Timer(timeInterval:interval,repeats:true) { [weak self] _ in MainActor.assumeIsolated {self?.poll()} }
        t.tolerance = interval*0.15
        RunLoop.main.add(t,forMode:.common)
        timer = t
    }
    private func poll() {
        guard let engine,!suspended else {return}
        let flags = NSEvent.modifierFlags
        if gate.idle && !tracing && flags.isDisjoint(with:[.command,.option,.shift]) {return}
        let profile=engine.gestureProfile
        let layout=profile?.layout ?? engine.defaultLayout
        if !gate.blocked && gate.since != nil && holdingProfileID != profile?.id {cancelForModeChange()}
        let key:(NSEvent.ModifierFlags,UInt) = switch layout.trigger {
            case "Right ⌥": (.option,0x40)
            case "Right ⇧": (.shift,0x04)
            default: (.command,0x10)
        }
        let down = flags.contains(key.0) && ((flags.rawValue & key.1) != 0 || (CGEventSource.flagsState(.combinedSessionState).rawValue & UInt64(key.1)) != 0)
        let others:NSEvent.ModifierFlags = [.command,.option,.shift,.function,.control]
        // On release, the same modifier can still be down on the left side.
        let other = !flags.intersection(others.subtracting(key.0)).isEmpty || NSEvent.pressedMouseButtons != 0 || (!down && flags.contains(key.0))
        let now = ProcessInfo.processInfo.systemUptime
        if down && gate.since == nil {holdingProfileID=profile?.id}
        let holding = down || gate.since != nil
        func age(_ events:[CGEventType]) -> TimeInterval {
            guard holding else {return .infinity}
            return events.map {CGEventSource.secondsSinceLastEventType(.combinedSessionState,eventType:$0)}.min() ?? .infinity
        }
        switch gate.step(.init(now:now,down:down,others:other,modifierAge:age([.flagsChanged]),keyAge:age([.keyDown]),
                               clickAge:age([.leftMouseDown,.rightMouseDown,.otherMouseDown]),padOpen:padOpen,delay:layout.delay)) {
        case .idle,.waiting: return
        case .blocked:
            if tracing {
                // The time limit ends a gesture without taking back a level the user chose.
                if !gate.expired {restoreLevel(trace.gesture)}
                end(cancel:true)
            }
            return
        case .released(let cancelled):
            guard tracing else {return}
            if hardware && !TouchSource.shared.live {streamFailed(released:true);return}
            if cancelled {restoreLevel(trace.gesture)}
            end(cancel:cancelled)
            return
        case .armed: break
        }
        if !tracing {
            generation += 1
            tracing = true
            practice = engine.practice
            trace.gesture = Interaction(layout:layout)
            trace.profileName=profile?.name ?? "Default"
            pending = nil;lastWrite=0
            writeProblem=nil;mutedBefore=nil;scrollAllowed=nil
            engine.refreshDevices()
            let tryTrackpad = layout.physical && now >= pointerUntil
            hardware = tryTrackpad && connect()
            if layout.physical && !hardware {
                if tryTrackpad {dropStream()}
                usePointer()
            } else {
                trace.inMap = hardware && map.listening
                trace.physical = hardware
                trace.message = startMessage
                if trace.inMap {hud?.orderOut(nil)} else {present()}
            }
            schedule(1/60)
        }
        if !hardware {
            let pos = NSEvent.mouseLocation
            let p = CGPoint(x:pos.x,y:-pos.y)
            if let last = trace.gesture?.points.last, Strokes.distance(last,p)<1.8 {return}
            trace.gesture?.zone = .center
            trace.gesture?.points.append(p)
        }
    }
    private var startMessage:String {
        (practice ? "Practice · " : "") + (hardware ? "Touch a zone or draw, then release the key" : "Pointer mode · draw, then release the key")
    }
    private func writePending() {
        if let (kind,v)=pending, !practice && kind != .off, let engine {
            if mutedBefore == nil {mutedBefore = kind == .volume && Devices.muted == true}
            writeProblem = engine.writeLevel(v,volumeControl:kind == .volume)
            lastWrite = ProcessInfo.processInfo.systemUptime
        }
        pending = nil
    }
    private func restoreLevel(_ stroke:Interaction?) {
        pending = nil
        guard let muted=mutedBefore else {return}
        mutedBefore = nil
        guard let engine, let (kind,level)=stroke?.rollback else {return}
        _ = engine.writeLevel(level,volumeControl:kind == .volume)
        if muted {_ = Devices.setMuted(true)}
    }
    private func accept(_ contact:Contact) {
        guard tracing,hardware,let engine,var stroke=trace.gesture else {return}
        let prefix = practice ? "Practice · " : ""
        guard stroke.admits(contact) else {
            let hint = prefix + "Lift your finger, then touch a zone"
            if trace.message != hint {trace.message = hint}
            return
        }
        switch contact {
        case .cancel:
            stroke.cancelled = true
        case .lifted:
            if stroke.zone == nil {
                if trace.message != startMessage {trace.message = startMessage}
            } else {
                stroke.lifted = true
                writePending()
                if let writeProblem {trace.message = writeProblem}
            }
        case .point(let p),.touch(let p):
            stroke.move(p)
            if !stroke.cancelled {
                switch stroke.zone {
                case .edge(let left):
                    let kind = (left ? stroke.layout.left : stroke.layout.right).kind
                    if kind == .scroll {
                        let pixels = stroke.scrollPixels()
                        if pixels == 0 {
                            if stroke.previousDelta == 0 {trace.message = prefix + "Page scroll · slide vertically"}
                        } else if practice || (canScroll && Devices.scroll(pixels)) {
                            trace.message = prefix + (pixels > 0 ? "Scroll up" : "Scroll down")
                        } else {
                            trace.message = "Page scroll needs Accessibility · select this edge in Trackpad Map"
                        }
                        break
                    }
                    if stroke.startValue == nil {stroke.startValue = kind == .volume ? engine.volume : engine.brightness}
                    if let (kind,v)=stroke.change() {
                        pending = (kind,v)
                        if ProcessInfo.processInfo.systemUptime-lastWrite > 0.035 {writePending()}
                        trace.message = writeProblem ?? prefix + kind.rawValue + " · " + String(Int(round(v*100))) + "%"
                    } else if stroke.previousDelta == 0 {
                        trace.message = prefix + (kind == .off ? "Edge off" : kind.rawValue + (stroke.startValue == nil ? " unavailable" : " · slide up or down"))
                    }
                case .button(let i):
                    trace.message = prefix + Layout.name(i) + " · " + stroke.layout.buttons[i].title
                case .center: trace.message = prefix + "Draw a symbol"
                default:break
                }
            }
        }
        if stroke.cancelled {trace.message = "Cancelled · release the key and try again";restoreLevel(stroke)}
        trace.gesture = stroke
    }
    private var canScroll:Bool {
        let allowed = scrollAllowed ?? Devices.canScroll
        scrollAllowed = allowed
        return allowed
    }
    private func present() {
        guard let engine else {return}
        if hud == nil {
            let view = NSHostingView(rootView:Overlay(trace:trace,engine:engine))
            let h = NSPanel(contentRect:.init(origin:.zero,size:view.fittingSize),styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
            h.level = .statusBar
            h.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
            h.backgroundColor = .clear
            h.isOpaque = false; h.ignoresMouseEvents = true
            h.hidesOnDeactivate = false
            h.contentView = view
            hud = h
        }
        if let screen = NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) {
            hud?.setFrameOrigin(NSPoint(x:screen.visibleFrame.midX-260,y:screen.visibleFrame.midY-168))
        }
        hud?.orderFrontRegardless()
    }
    // An interrupted slide puts its level back, just like one the user cancels.
    private func abandon() {
        restoreLevel(trace.gesture)
        end(cancel:true)
    }
    private func end(cancel:Bool) {
        tracing = false
        let pointer = !hardware
        if hardware {
            hardware = false
            if !map.listening {healthCheck?.cancel();TouchSource.shared.stop()}
        }
        if engine?.hold == true {schedule(0.075)}
        guard !cancel, let stroke = trace.gesture,!stroke.cancelled, stroke.zone != nil,
              // Holding the key without really moving the pointer isn't an attempt at a symbol.
              !pointer || Strokes.extent(stroke.points) >= 24 else {
            hud?.orderOut(nil); trace.inMap=false; trace.gesture=nil; pending=nil;return
        }
        let token = generation
        writePending()
        if let writeProblem {trace.message = writeProblem}
        if let (name,target) = stroke.result {
            trace.message = (practice ? "Practice · " : "") + name + " → " + target.title
            if !practice && !target.empty {
                hud?.orderOut(nil)
                trace.gesture = nil
                trace.inMap = false
                engine?.launch(target)
                return
            }
        } else if stroke.zone == .center {trace.message = "No match"}
        DispatchQueue.main.asyncAfter(deadline:.now()+0.7) { [weak self] in
            guard let self, self.generation == token else {return}
            self.hud?.orderOut(nil);self.trace.inMap = false;self.trace.gesture = nil
        }
    }
    func flash(_ message:String) {
        generation += 1
        let token = generation
        trace.inMap = false
        trace.message = message; trace.gesture = nil; trace.physical = false
        present()
        DispatchQueue.main.asyncAfter(deadline:.now()+1.6) { [weak self] in
            if self?.generation == token {self?.hud?.orderOut(nil)}
        }
    }
    // Give focus back to the app the pad interrupted unless Foldbar still has a window to show.
    func dismiss(returnFocus:Bool=true) {
        let closing = padOpen ? window : nil
        window?.orderOut(nil); window?.contentView = nil; window = nil
        let app = previousApp
        previousApp = nil
        guard returnFocus,let closing,let app,!app.isTerminated,NSApp.isActive,
              !NSApp.windows.contains(where:{$0 !== closing && $0.isVisible && $0.styleMask.contains(.titled)}) else {return}
        NSApp.yieldActivation(to:app)
        app.activate(from:.current)
    }
    func windowDidResignKey(_ notification: Notification) {
        if (notification.object as? NSPanel) === window {window?.orderOut(nil)}
    }
    func pad() {
        if padOpen {dismiss();return}
        guard let engine else {return}
        cancelForModeChange()
        let front=NSWorkspace.shared.frontmostApplication
        previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        engine.updateForeground(front)
        let profile=engine.gestureProfile
        engine.refreshDevices()
        engine.deviceWarning = ""
        let view = NSHostingView(rootView:PadContent(tracker:self,engine:engine,layout:profile?.layout ?? engine.defaultLayout,profileName:profile?.name ?? "Default",profileID:profile?.id))
        let w = NSPanel(contentRect:.init(origin:.zero,size:view.fittingSize),styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false)
        w.title = "Foldbar Gesture Pad"; w.titleVisibility = .hidden; w.titlebarAppearsTransparent = true
        w.level = .floating
        w.delegate = self
        w.isReleasedWhenClosed = false
        w.contentView = view
        w.center()
        window = w
        NSApp.activate(ignoringOtherApps:true)
        w.makeKeyAndOrderFront(nil)
    }
}
