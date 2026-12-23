import Foundation
import CoreGraphics
@main enum Tests {
    static func main() {
        var passed = 0
        for g in Glyph.allCases {
            for scale in [0.8,1.0,2.0,4.0] {
                for aspect in [0.84,1.0,1.25] {
                    let p = g.example.enumerated().map { i,a in CGPoint(x:400+a.x*scale+Double(i%3),y:90+a.y*scale*aspect) }
                    precondition(Strokes.recognize(p)==g, g.rawValue)
                    passed += 1
                }
            }
        }
        let c = Glyph.circle.example
        precondition(Strokes.recognize(Array(c.reversed())) == .circle)
        precondition(Strokes.recognize(Array(c[12...])+Array(c[1...12])) == .circle)
        for bad in [[],[CGPoint.zero], [.zero,.init(x:60,y:50)], [.zero,.init(x:0,y:90)], [.zero,.init(x:3,y:4)],Array(Glyph.zig.example.reversed())] {
            precondition(Strokes.recognize(bad)==nil)
        }
        print("Passed \(passed+8) gesture checks")
    }
}
