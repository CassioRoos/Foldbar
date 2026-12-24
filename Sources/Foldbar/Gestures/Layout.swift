import Foundation
import CoreGraphics

enum Strip: String,CaseIterable,Codable {
    case volume = "Volume", brightness = "Brightness", scroll = "Page scroll", off = "Off"
    var icon:String { switch self {case .volume:"speaker.wave.2.fill";case .brightness:"sun.max.fill";case .scroll:"arrow.up.arrow.down";case .off:"minus"} }
}
struct Edge:Codable,Equatable {
    var kind:Strip
    var inverted = false
    var gain = 1.0
    func value(from start:Float,delta:CGFloat)->Float {
        let change = Float(delta*gain)*(inverted ? -1 : 1)
        return min(1,max(kind == .brightness ? 0.05 : 0,start+change))
    }
}

struct Destination:Codable,Equatable {
    var action:Intent = .off
    var app:String?
    var bundleID:String?
    var empty:Bool { app == nil && action == .off }
    var icon:String {app != nil ? "app.fill" : empty ? "plus" : action.icon}
    var title:String {
        if let app { return URL(fileURLWithPath:app).deletingPathExtension().lastPathComponent }
        return empty ? "Unassigned" : action.title
    }
    var label:String {
        if app != nil {return title}
        switch action {
        case .capture: return "Select area"
        case .desktop: return "Desktop"
        case .mute: return "Mute"
        case .awake: return "Keep awake"
        case .off: return "Assign"
        default: return title
        }
    }
}

struct SymbolModel:Identifiable,Codable,Equatable {
    var id:String
    var name:String
    var points:[CGPoint]
    var target = Destination()
    var base:Glyph? {Glyph(rawValue:id)}
    var hint:String {base?.hint ?? "Custom · draw in the saved direction"}
    static var starter:[SymbolModel] {Glyph.allCases.map {SymbolModel(id:$0.id,name:$0.id,points:$0.example)}}
}

struct Layout:Codable,Equatable {
    var buttons = Array(repeating:Destination(), count:8)
    var symbols = SymbolModel.starter
    var left = Edge(kind:.volume)
    var right = Edge(kind:.brightness)
    var band:Double = 0.19
    var rail:Double = 0.14
    var physical = true
    var delay: Double = 0.32
    var trigger = "Right ⌘"
    static let triggers = ["Right ⌘","Right ⌥","Right ⇧"]
    static let delays = 0.15...0.800001
    static let bands = 0.10...0.30
    static let rails = 0.08...0.25
    static let gains = 0.25...2.0
    var valid:Bool {
        buttons.count == 8 && symbols.count >= 5 && Set(symbols.map(\.id)).count == symbols.count &&
        Self.bands.contains(band) && Self.rails.contains(rail) &&
        [left,right].allSatisfy{Self.gains.contains($0.gain)}
    }
    static func initial() -> Layout {
        var l = Layout()
        l.buttons[0] = Destination(action:.capture)
        return l
    }
    func match(_ p:[CGPoint]) -> SymbolModel? {
        let sample = Strokes.sample(p)
        guard sample.count==49 else {return nil}
        var best:Double = 0.102
        var custom:SymbolModel?
        for s in symbols where s.base == nil {
            // The editor saves 49 evenly sampled points on a normalized 100 x 100 canvas.
            // Sampling again would change point spacing on non-square drawings.
            let ref = s.points.count == 49 ? s.points.map {CGPoint(x:$0.x/100,y:$0.y/100)} : Strokes.sample(s.points)
            guard ref.count == sample.count else {continue}
            let distance = zip(sample,ref).reduce(0.0){ $0+Strokes.distance($1.0,$1.1) } / Double(sample.count)
            if distance < best {best = distance;custom = s}
        }
        if let custom {return custom}
        if let base = Strokes.recognize(p) {return symbols.first{$0.id == base.id}}
        return nil
    }
    enum Zone: Equatable {
        case button(Int), edge(Bool), center
    }
    func region(_ p:CGPoint)->Zone {
        // Both edges include the corners. Only the space between them
        // belongs to the four buttons in each row.
        if p.x < rail {return .edge(true)}
        if p.x >= 1-rail {return .edge(false)}
        let column = (1-2*rail)/4
        let n = (1...3).reduce(0) { count,i in p.x >= rail + Double(i)*column ? i : count }
        if p.y < band {return .button(n)}
        if p.y >= 1-band {return .button(n+4)}
        return .center
    }
    func buttonHint(_ i:Int) -> String {
        let pitch = (1-rail*2)/4
        let mid = rail+(Double(i%4)+0.5)*pitch
        let horizontal = Int(round(mid*100))
        let vertical = i < 4 ? "top" : "bottom"
        return "Hold \(trigger). Touch the \(vertical) row about \(horizontal)% across from the left, then release the key."
    }
    static func name(_ i:Int) ->String {(i<4 ? "Top " : "Bottom ")+String(i%4+1)}
}

// Reads a layout saved by any Foldbar version. Backup files keep the strict decoding above.
extension Layout {
    static let key = "trackpadLayout"
    static func restore(_ defaults:UserDefaults = .standard) ->Layout {
        guard let data = defaults.data(forKey:key) else {return initial()}
        guard let saved = recover(data) else {
            SavedData.setAside(data,key:key,in:defaults)
            return initial()
        }
        if saved.lost {SavedData.setAside(data,key:key,in:defaults)}
        return saved.layout
    }
    // `lost` means a saved choice could not be kept. A setting that was never saved isn't a loss.
    static func recover(_ data:Data) ->(layout:Layout,lost:Bool)? {
        var lost = false
        var value = try? JSONDecoder().decode(Layout.self,from:data)
        if value == nil {
            guard let saved = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
                  let clean = try? JSONSerialization.data(withJSONObject:readable(saved,&lost)) else {return nil}
            value = SavedData.decode(clean,filling:initial())
        }
        guard let value else {return nil}
        let repaired = value.repaired()
        return (repaired,lost || repaired != value)
    }
    func repaired() ->Layout {
        let normal = Layout()
        var l = self
        l.buttons = Array((l.buttons+normal.buttons).prefix(8))
        var ids = Set<String>()
        l.symbols = l.symbols.filter{ids.insert($0.id).inserted}
        l.symbols += normal.symbols.filter{!ids.contains($0.id)}
        if !Self.bands.contains(l.band) {l.band = normal.band}
        if !Self.rails.contains(l.rail) {l.rail = normal.rail}
        if !Self.gains.contains(l.left.gain) {l.left.gain = normal.left.gain}
        if !Self.gains.contains(l.right.gain) {l.right.gain = normal.right.gain}
        if !Self.delays.contains(l.delay) {l.delay = normal.delay}
        if !Self.triggers.contains(l.trigger) {l.trigger = normal.trigger}
        return l
    }
    private static func reads<T:Decodable>(_ type:T.Type,_ value:Any) ->Bool {
        guard let data = try? JSONSerialization.data(withJSONObject:value,options:.fragmentsAllowed) else {return false}
        return (try? JSONDecoder().decode(type,from:data)) != nil
    }
    // Turn off only the assignment this version doesn't know and keep everything beside it.
    private static func target(_ saved:Any?,_ lost:inout Bool) ->[String:Any] {
        let off:[String:Any] = ["action":Intent.off.rawValue]
        guard let saved else {return off}
        guard var item = saved as? [String:Any] else {lost = true;return off}
        if let action = item["action"], !reads(Intent.self,action) {lost = true;item["action"] = nil}
        item.merge(off) {old,_ in old}
        if !reads(Destination.self,item) {lost = true;return off}
        return item
    }
    private static func readable(_ saved:[String:Any],_ lost:inout Bool) ->[String:Any] {
        var json = saved
        if let list = saved["buttons"] {
            if let list = list as? [Any] {json["buttons"] = list.map{target($0,&lost)}}
            else {lost = true;json["buttons"] = nil}
        }
        if let list = saved["symbols"] {
            if let list = list as? [Any] {
                json["symbols"] = list.compactMap { entry ->[String:Any]? in
                    guard var symbol = entry as? [String:Any] else {lost = true;return nil}
                    symbol["target"] = target(symbol["target"],&lost)
                    if !reads(SymbolModel.self,symbol) {lost = true;return nil}
                    return symbol
                }
            } else {lost = true;json["symbols"] = nil}
        }
        for side in ["left","right"] {
            guard let value = saved[side] else {continue}
            guard var edge = value as? [String:Any] else {lost = true;json[side] = nil;continue}
            if let kind = edge["kind"], !reads(Strip.self,kind) {lost = true;edge["kind"] = Strip.off.rawValue}
            if let value = edge["inverted"], !reads(Bool.self,value) {lost = true;edge["inverted"] = nil}
            if let value = edge["gain"], !reads(Double.self,value) {lost = true;edge["gain"] = nil}
            json[side] = edge
        }
        for key in ["band","rail","delay"] {
            if let value = saved[key], !reads(Double.self,value) {lost = true;json[key] = nil}
        }
        if let value = saved["physical"], !reads(Bool.self,value) {lost = true;json["physical"] = nil}
        if let value = saved["trigger"], !reads(String.self,value) {lost = true;json["trigger"] = nil}
        return json
    }
}

// Decides when a held modifier becomes a gesture. A key or click during the hold means the
// modifier belongs to a shortcut, so nothing starts again until the trigger is released.
struct HoldGate {
    struct Input {
        var now:TimeInterval
        var down:Bool
        var others = false
        // Seconds since the last modifier change, key press and mouse click anywhere.
        var modifierAge:TimeInterval = 0
        var keyAge:TimeInterval = .infinity
        var clickAge:TimeInterval = .infinity
        var padOpen = false
        var delay:TimeInterval
    }
    enum Step:Equatable {case idle, waiting, armed, blocked, released(cancelled:Bool)}
    static let limit:TimeInterval = 10
    private(set) var since:TimeInterval?
    private(set) var blocked = false
    private(set) var expired = false
    private var armed = false
    var idle:Bool {since == nil && !blocked}
    mutating func block() {blocked = true}
    mutating func reset() {self = HoldGate()}
    mutating func step(_ i:Input) ->Step {
        if !i.down {
            guard let since else {reset();return .idle}
            let cancelled = blocked || i.others || i.padOpen || i.keyAge < i.now-since
            reset()
            return .released(cancelled:cancelled)
        }
        // Polling can notice the trigger slightly late. Count keys from the real press.
        let start = since ?? i.now-min(max(0,i.modifierAge),0.1)
        since = start
        let held = i.now-start
        if held > Self.limit && !blocked {expired = true}
        // Tap to click reports a click for a deliberate touch, so clicks only matter before arming.
        if i.others || i.padOpen || held > Self.limit || i.keyAge < held || (!armed && i.clickAge < held) {blocked = true}
        if blocked {return .blocked}
        guard held >= i.delay else {return .waiting}
        armed = true
        return .armed
    }
}

// The initial touch owns the entire stroke. A second finger cancels it.
struct Interaction {
    var layout:Layout
    var zone:Layout.Zone?
    var first:CGPoint?
    var last:CGPoint?
    var points = [CGPoint]()
    var cancelled = false
    var lifted = false
    var maxMovement:CGFloat = 0
    var previousDelta:CGFloat = 0
    var startValue: Float?
    private var settled = false
    private var vertical = false
    init(layout:Layout) {self.layout = layout}
    private var strip:Edge? {
        guard case .edge(let isLeft) = zone else {return nil}
        return isLeft ? layout.left : layout.right
    }
    // A finger that was resting before the hold never starts a stroke.
    // Wait for it to lift or for a contact that has just landed.
    mutating func admits(_ contact:Contact) ->Bool {
        switch contact {
        case .touch,.lifted: settled = true
        case .point,.cancel: break
        }
        return settled
    }
    mutating func move(_ p:CGPoint) {
        if lifted || !p.x.isFinite || !p.y.isFinite {cancelled = true}
        if cancelled {return}
        if first == nil {first = p;zone = layout.region(p)}
        guard let first else {return}
        maxMovement = max(maxMovement,Strokes.distance(p,first))
        if case .button = zone, layout.region(p) != zone || maxMovement > 0.065 {cancelled=true}
        if let strip, strip.kind != .off, !vertical {
            // Compare physical distances. The trackpad is about one and a half times as wide as it is tall.
            let across = abs(p.x-first.x)*1.5, along = abs(p.y-first.y)
            if along >= (strip.kind == .scroll ? 0.008 : 0.018) && along > 1.2*across {vertical = true}
            else if across > 0.06 {cancelled = true}
        }
        if last == nil || Strokes.distance(p,last!) > 0.0015 {
            if zone == .center && points.count < 2048 {points.append(CGPoint(x:p.x*750,y:p.y*500))}
            last = p
        }
    }
    mutating func scrollPixels() -> Int32 {
        guard !cancelled, vertical, let edge = strip, let first, let last else {return 0}
        guard edge.kind == .scroll else {return 0}
        let total = first.y-last.y
        if previousDelta == 0 && abs(total) < 0.008 {return 0}
        let pixels = ((total-previousDelta)*1200*edge.gain).rounded()
        guard pixels != 0 else {return 0}
        previousDelta = total
        return Int32(min(4000,max(-4000,edge.inverted ? -pixels : pixels)))
    }
    mutating func change()->(Strip,Float)? {
        guard !cancelled, vertical, let edge = strip, let first, let last, let startValue else {return nil}
        let delta = first.y-last.y
        guard edge.kind != .off, edge.kind != .scroll, (previousDelta != 0 || abs(delta)>0.018),abs(delta-previousDelta)>0.004 else {return nil}
        previousDelta = delta
        return (edge.kind,edge.value(from:startValue,delta:delta))
    }
    // The level to put back when an unfinished slide is cancelled. Lifting the finger keeps the new level.
    var rollback:(Strip,Float)? {
        guard !lifted, previousDelta != 0, let edge = strip, let startValue,
              edge.kind == .volume || edge.kind == .brightness else {return nil}
        return (edge.kind,startValue)
    }
    var result:(String,Destination)? {
        if cancelled {return nil}
        switch zone {
        case .button(let i): return (Layout.name(i),layout.buttons[i])
        case .center:
            guard let match = layout.match(points) else {return nil}
            return (match.name,match.target)
        default:return nil
        }
    }
}

struct MapSample: Equatable {
    var point:CGPoint?
    var multiple = false
    init(_ contact:Contact = .lifted) {
        switch contact {
        case .point(let p),.touch(let p): point = p
        case .cancel: multiple = true
        case .lifted: break
        }
    }
}

extension Layout {
    // Every surface uses the same bounds. Leave half a gap on each shared border.
    func zoneRect(_ zone: Zone, size: CGSize) -> CGRect {
        let w = size.width, h = size.height
        let row = h*CGFloat(band), side = w*CGFloat(rail)
        switch zone {
        case .button(let i):
            let pitch = (w-2*side)/4
            return CGRect(x:side+CGFloat(i%4)*pitch+3,y:i<4 ? 0 : h-row+3,width:max(0,pitch-6),height:max(0,row-3))
        case .edge(let left):
            return CGRect(x:left ? 0 : w-side+3,y:0,width:max(0,side-3),height:max(0,h))
        case .center:
            return CGRect(x:side+3,y:row+3,width:max(0,w-2*side-6),height:max(0,h-2*row-6))
        }
    }
}
