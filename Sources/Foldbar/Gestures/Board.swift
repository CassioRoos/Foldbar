import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct Assignment: View {
    let name:String
    @Binding var target:Destination
    var body:some View {
        Menu {
            Button("Unassigned") { target = Destination() }
            Button("Choose Application…") {
                let picker = NSOpenPanel()
                picker.title = "Choose an app for " + name
                picker.prompt = "Assign"
                picker.allowedContentTypes = [.applicationBundle]
                picker.directoryURL = URL(fileURLWithPath:"/Applications")
                picker.canChooseDirectories = false
                picker.allowsMultipleSelection = false
                if picker.runModal() == .OK, let url=picker.url {
                    target = Destination(app:url.path,bundleID:Bundle(url:url)?.bundleIdentifier)
                }
            }
            Divider()
            ForEach(Intent.allCases.filter{$0 != .off},id:\.self) { a in
                Button {target = Destination(action:a)} label:{Label(a.title, systemImage:a.icon)}
            }
        } label:{
            HStack {
                Image(systemName:target.icon)
                Text(target.title).lineLimit(1).truncationMode(.middle)
            }
        }.frame(width:210).accessibilityLabel(name + " · " + target.title)
    }
}

struct LevelStrip:View {
    let edge:Edge
    let level:Float?
    let selected:Bool
    let editable:Bool
    // Reads the level again, because the volume keys may have changed it since the pad opened.
    let refresh:()->Float?
    let perform:(CGFloat)->Void
    let pick:()->Void
    @State private var origin:Float?
    @State private var start:CGPoint?
    private var adjustable:Bool {!editable && (edge.kind == .volume || edge.kind == .brightness)}
    private func adjust(_ direction:AccessibilityAdjustmentDirection) {
        guard let now = refresh() else {perform(0);return}
        perform(CGFloat(min(1,max(edge.kind == .brightness ? 0.05 : 0,now+(direction == .increment ? 0.0625 : -0.0625)))))
    }
    var body:some View {
        if adjustable {
            strip.accessibilityElement(children:.ignore).accessibilityLabel(edge.kind.rawValue)
                .accessibilityValue(level.map{"\(Int(round($0*100)))%"} ?? "Unavailable")
                .accessibilityAdjustableAction(adjust)
        } else {
            strip.accessibilityElement(children:.ignore).accessibilityLabel(edge.kind.rawValue + " strip")
                .accessibilityAddTraits(editable ? .isButton : []).accessibilityAction {if editable {pick()}}
        }
    }
    private var strip:some View {
        GeometryReader { proxy in
            let amount = edge.kind == .off ? 0 : max(0,min(1,level ?? 0))
            let tint = edge.kind == .brightness ? Color.orange : Color.cyan
            ZStack {
                RoundedRectangle(cornerRadius:12).fill(tint.opacity(selected ? 0.28 : 0.09))
                if edge.kind == .scroll {
                    VStack(spacing:8) {
                        Image(systemName:edge.kind.icon)
                        Text("Scroll").font(.caption)
                    }.foregroundStyle(tint)
                } else if edge.kind != .off {
                    Capsule().fill(.white.opacity(0.12))
                        .overlay(alignment:.bottom){GeometryReader { gauge in
                            VStack(spacing:0) {Spacer(minLength:0);Capsule().fill(tint).frame(height:gauge.size.height*CGFloat(amount))}
                        }}
                        .frame(width:5).padding(.vertical,39)
                    VStack {
                        Image(systemName:edge.kind.icon).font(.system(size:15)).foregroundStyle(tint)
                        Spacer()
                        Text(level == nil ? "—" : "\(Int(round(amount*100)))%").font(.system(size:10,weight:.semibold)).monospacedDigit()
                    }.padding(.vertical,12)
                } else { Image(systemName:"minus").foregroundStyle(.secondary) }
            }.contentShape(Rectangle())
            .overlay(RoundedRectangle(cornerRadius:12).stroke(selected ? tint : .clear,lineWidth:2))
            .onTapGesture {if editable {pick()}}
            .gesture(DragGesture(minimumDistance:2).onChanged { v in
                if editable {pick();return}
                guard edge.kind != .off else {return}
                if start != v.startLocation {
                    start = v.startLocation
                    origin = edge.kind == .scroll ? nil : refresh()
                }
                guard let origin else {perform(0);return}
                perform(CGFloat(edge.value(from:origin,delta:-v.translation.height/max(1,proxy.size.height))))
            }.onEnded {_ in origin=nil;start=nil})
        }
    }
}

// Use identical geometry for the editable map, the on-screen pad and the HUD.
struct ZoneGrid<Key:View,Side:View,Middle:View>: View {
    let layout: Layout
    let key: (Int,CGFloat) -> Key
    let edge: (Bool) -> Side
    let middle: () -> Middle
    var body:some View {
        GeometryReader { g in
            ZStack(alignment:.topLeading) {
                ForEach(0..<8,id:\.self) { i in
                    let r = layout.zoneRect(.button(i),size:g.size)
                    key(i,r.width).frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
                }
                ForEach([true,false],id:\.self) { left in
                    let r = layout.zoneRect(.edge(left),size:g.size)
                    edge(left).frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
                }
                let r = layout.zoneRect(.center,size:g.size)
                middle().frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
            }.frame(width:g.size.width,height:g.size.height)
        }
    }
}

struct Board:View {
    @ObservedObject var engine:Engine
    var overrideLayout:Layout? = nil
    private var layout:Layout {overrideLayout ?? engine.layout}
    var selected:Layout.Zone?
    var editable = false
    var hud = false
    var pointer:CGPoint?
    var trail:[CGPoint] = []
    var overlayText:String = ""
    var choose:(Layout.Zone)->Void = {_ in}
    var stroke:([CGPoint])->Void = {_ in}
    var body:some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment:.topLeading) {
                ZoneGrid(layout:layout,key:button,edge:edge) {
                    ZStack {
                        RoundedRectangle(cornerRadius:12).fill(Color.white.opacity(0.045))
                        if hud {
                            if trail.count < 2 {centerHelp}
                        } else if editable {centerHelp}
                        else {DrawArea(practice:false,finished:stroke)}
                    }.contentShape(Rectangle()).onTapGesture {if editable {choose(.center)}}
                }
                if hud {
                    StrokeView(points:trail.map{CGPoint(x:$0.x*w/750,y:$0.y*h/500)},width:3.2)
                    if let p=pointer {
                        Circle().fill(.white).frame(width:11,height:11).shadow(color:.cyan,radius:6)
                            .position(x:p.x*w,y:p.y*h)
                    }
                }
            }.frame(width:w,height:h)
        }.padding(7).background(Color(red:0.055,green:0.083,blue:0.136),in:RoundedRectangle(cornerRadius:18))
            .foregroundStyle(.white)
    }
    var centerHelp:some View {
        VStack(spacing:9) {
            HStack(spacing:16) {
                ForEach(layout.symbols.prefix(5)) { s in
                    StrokeView(points:s.points,fit:true,width:2.4,color:s.target.empty ? .white.opacity(0.55) : .cyan).frame(width:25,height:25)
                }
            }
            Text(overlayText.isEmpty ? "Edit center symbols" : overlayText).font(.callout).foregroundStyle(.white.opacity(0.85)).lineLimit(2)
        }
    }
    func edge(_ left:Bool) ->some View {
        let e = left ? layout.left : layout.right
        func current()->Float? {e.kind == .volume ? engine.volume : engine.brightness}
        return LevelStrip(edge:e,level:current(),selected:selected == .edge(left),editable:editable,refresh:{
            engine.refreshDevices()
            return current()
        },perform:{v in
            guard !hud else {return}
            if e.kind == .scroll {engine.deviceWarning = "Page scroll uses the physical trackpad over the target app."}
            else if current() == nil {engine.deviceWarning = e.kind.rawValue + " unavailable"}
            else if engine.practice {engine.deviceWarning = "Practice · " + e.kind.rawValue + " · " + String(Int(round(v*100))) + "%"}
            else {engine.deviceWarning = ""; engine.setLevel(Float(v),volumeControl:e.kind == .volume)}
        },pick:{choose(.edge(left))})
    }
    func button(_ i:Int, _ width:CGFloat) -> some View {
        let a = layout.buttons[i]
        let on = selected == .button(i)
        return Button {choose(.button(i))} label:{
            VStack(spacing:3) {
                if let path = a.app {
                    Image(nsImage:NSWorkspace.shared.icon(forFile:path)).resizable().frame(width:16,height:16)
                } else {
                    Image(systemName:a.icon).font(.system(size:13,weight:.medium))
                        .foregroundStyle(on ? .white : a.empty ? .white.opacity(0.46) : .cyan)
                }
                Text(a.empty ? Layout.name(i) : a.label).font(.system(size:width < 77 ? 10:11,weight:.medium))
                    .lineLimit(1).minimumScaleFactor(0.78).foregroundStyle(.white.opacity(a.empty && !on ? 0.64 : 1))
            }.padding(.horizontal,3).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(on ? Color.blue : Color.white.opacity(0.085),in:RoundedRectangle(cornerRadius:10))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(Layout.name(i)+" · "+a.title).accessibilityLabel(Layout.name(i)+" · "+a.title)
    }
}

struct EdgeEditor:View {
    let name:String
    @Binding var edge:Edge
    // The permission check is slow, so don't repeat it for every slider step.
    @State private var canScroll = true
    private func check() {if edge.kind == .scroll {canScroll = Devices.canScroll}}
    var body:some View {
        VStack(spacing:9) {
            HStack {
                Text(name).font(.headline)
                Picker(name,selection:$edge.kind) {ForEach(Strip.allCases,id:\.self){Text($0.rawValue).tag($0)}}.labelsHidden().frame(width:145)
                if edge.kind == .scroll {
                    if canScroll {Text("Physical trackpad only").font(.caption).foregroundStyle(.secondary)}
                    else {
                        Button("Needs Accessibility…") {
                            // Adds Foldbar to the list, so there is an entry to switch on.
                            Devices.requestScroll()
                            if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {NSWorkspace.shared.open(url)}
                        }.help("Optional for live page scrolling. Open Accessibility settings.")
                    }
                }
                Spacer()
                Toggle("Reverse direction",isOn:$edge.inverted).disabled(edge.kind == .off)
            }
            HStack {
                Text("Sensitivity")
                Slider(value:$edge.gain,in:0.25...2,step:0.05).accessibilityLabel(name+" sensitivity")
                    .accessibilityValue(String(format:"%.2f times",edge.gain))
                Text(String(format:"%.2f×",edge.gain)).monospacedDigit()
            }.disabled(edge.kind == .off)
        }.frame(height:64)
            .onAppear{check()}.onChange(of:edge.kind){_,_ in check()}
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in check()}
    }
}

struct SymbolSheet:View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var engine:Engine
    @State private var name = ""
    @State private var points = [CGPoint]()
    @State private var hint = "Draw with a click and drag. Redraw to replace your sample."
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            Text("New symbol").font(.title2.bold())
            TextField("Name",text:$name).textFieldStyle(.roundedBorder)
            DrawArea(practice:true) { raw in
                points = []
                let ref = Strokes.sample(raw)
                if ref.isEmpty {hint="Use a larger shape with both width and height."}
                else if let s=engine.layout.match(raw){hint="Too close to " + s.name + ". Try a different shape."}
                else {
                    points=ref.map{CGPoint(x:100*$0.x,y:100*$0.y)}
                    hint="Ready. You can assign an app or action later."
                }
            }.frame(height:210)
            Text(hint).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Button("Save symbol") {
                    engine.layout.symbols.append(SymbolModel(id:UUID().uuidString,name:name.trimmingCharacters(in:.whitespacesAndNewlines),points:points))
                    dismiss()
                }.keyboardShortcut(.defaultAction)
                .disabled(points.isEmpty || name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || name.count>32 || engine.layout.symbols.contains{$0.name.lowercased()==name.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()})
            }
        }.padding(24).frame(width:490)
    }
}
