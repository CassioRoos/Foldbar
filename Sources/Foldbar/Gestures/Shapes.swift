import Foundation
import CoreGraphics

enum Glyph: String, CaseIterable, Identifiable {
    case circle = "Circle", tick = "Check", zig = "Z", roof = "Caret", cross = "Hook"
    var id: String { rawValue }
    var hint: String {
        switch self {
        case .circle: "Start anywhere, either direction"
        case .tick: "Down-right, then up-right"
        case .zig: "Right, down-left, then right"
        case .roof: "Up-right, then down-right"
        case .cross: "Down, then right"
        }
    }
    var example: [CGPoint] {
        switch self {
        case .circle:
            return (0...48).map { i in
                let t = Double(i)*Double.pi/24
                return CGPoint(x:50 + 50*cos(t),y:50 + 50*sin(t))
            }
        case .tick: return [.init(x:0,y:46),.init(x:33,y:85),.init(x:100,y:5)]
        case .zig: return [.zero,.init(x:100,y:0),.init(x:0,y:90),.init(x:100,y:90)]
        case .roof: return [.init(x:0,y:80),.init(x:50,y:5),.init(x:100,y:80)]
        case .cross: return [.zero,.init(x:0,y:95),.init(x:80,y:95)]
        }
    }
}

enum Strokes {
    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x-a.x,b.y-a.y) }
    static func bounds(_ p: [CGPoint]) -> CGRect {
        p.reduce(CGRect.null) { $0.union(CGRect(origin:$1,size:.zero)) }
    }
    static func fit(_ p: [CGPoint], within size: CGSize, padding: CGFloat) -> [CGPoint] {
        let r = bounds(p)
        if r.isNull { return [] }
        let k = min((size.width-2*padding)/max(1,r.width), (size.height-2*padding)/max(1,r.height))
        return p.map { CGPoint(x: size.width/2+($0.x-r.midX)*k, y:size.height/2+($0.y-r.midY)*k) }
    }
    static func sample(_ raw:[CGPoint]) -> [CGPoint] {
        guard raw.count>1 else { return [] }
        let r = bounds(raw)
        guard r.width >= 24, r.height >= 20, (0.31...3.6).contains(r.width/r.height) else {return []}
        var d = [CGFloat(0)]
        for i in 1..<raw.count { d.append(d.last! + distance(raw[i-1],raw[i])) }
        let length = d.last!
        guard length >= 62, length <= 5.2 * max(r.width,r.height) else {return []}
        var idx = 1
        var out = [CGPoint]()
        for i in 0...48 {
            let target = CGFloat(i)*length/48
            while idx < raw.count-1 && d[idx] < target {idx += 1}
            let u = (target-d[idx-1])/max(0.00001,d[idx]-d[idx-1])
            let a = raw[idx-1], b = raw[idx]
            out.append(CGPoint(x:(a.x+(b.x-a.x)*u-r.minX)/r.width,y:(a.y+(b.y-a.y)*u-r.minY)/r.height))
        }
        return out
    }
    static func recognize(_ raw: [CGPoint]) -> Glyph? {
        let s = sample(raw)
        guard let first=s.first, let last=s.last else {return nil}
        if distance(first,last) < 0.4 {
            var turn: CGFloat = 0, variation: CGFloat = 0
            for i in 1..<s.count {
                let a = s[i-1], b = s[i]
                let delta = atan2(b.y-0.5,b.x-0.5) - atan2(a.y-0.5,a.x-0.5)
                turn += atan2(sin(delta),cos(delta))
                variation += abs(distance(b,.init(x:0.5,y:0.5))-0.5)
            }
            if (5.25...7.32).contains(abs(turn)), variation/48 < 0.11 { return .circle }
            return nil
        }
        var best: (CGFloat,Glyph?) = (0.157,nil)
        for shape in Glyph.allCases where shape != .circle {
            let t = sample(shape.example)
            guard distance(first,t.first!) < 0.43, distance(last,t.last!) < 0.43 else { continue }
            let cost = zip(s,t).reduce(CGFloat.zero) { $0+distance($1.0,$1.1) } / CGFloat(s.count)
            if cost < best.0 { best = (cost,shape) }
        }
        return best.1
    }
}
