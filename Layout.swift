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
    var valid:Bool {
        buttons.count == 8 && symbols.count >= 5 && Set(symbols.map(\.id)).count == symbols.count &&
        (0.10...0.30).contains(band) && (0.08...0.25).contains(rail) &&
        [left,right].allSatisfy{(0.25...2).contains($0.gain)}
    }
    static func initial() -> Layout {
        var l = Layout()
        l.buttons[0] = Destination(action:.capture)
        return l
    }
    static func restore() ->Layout {
        guard let data = UserDefaults.standard.data(forKey:"trackpadLayout"),
              let value = try? JSONDecoder().decode(Layout.self,from:data),value.valid else {return initial()}
        return value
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
    mutating func move(_ p:CGPoint) {
        if lifted || !p.x.isFinite || !p.y.isFinite {cancelled = true}
        if cancelled {return}
        if first == nil {first = p;zone = layout.region(p)}
        guard let first else {return}
        maxMovement = max(maxMovement,Strokes.distance(p,first))
        if case .button = zone, layout.region(p) != zone || maxMovement > 0.065 {cancelled=true}
        if last == nil || Strokes.distance(p,last!) > 0.0015 {
            if zone == .center && points.count < 2048 {points.append(CGPoint(x:p.x*750,y:p.y*500))}
            last = p
        }
    }
    mutating func scrollPixels() -> Int32 {
        guard !cancelled, case .edge(let left) = zone, let first, let last else {return 0}
        let edge = left ? layout.left : layout.right
        guard edge.kind == .scroll else {return 0}
        let total = first.y-last.y
        if previousDelta == 0 && abs(total) < 0.008 {return 0}
        let pixels = ((total-previousDelta)*1200*edge.gain).rounded()
        guard pixels != 0 else {return 0}
        previousDelta = total
        return Int32(min(4000,max(-4000,edge.inverted ? -pixels : pixels)))
    }
    mutating func change()->(Strip,Float)? {
        guard !cancelled,case .edge(let isLeft) = zone, let first, let last, let startValue else {return nil}
        let edge = isLeft ? layout.left : layout.right
        let delta = first.y-last.y
        guard edge.kind != .off, edge.kind != .scroll, (previousDelta != 0 || abs(delta)>0.018),abs(delta-previousDelta)>0.004 else {return nil}
        previousDelta = delta
        return (edge.kind,edge.value(from:startValue,delta:delta))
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
        case .point(let p): point = p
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
