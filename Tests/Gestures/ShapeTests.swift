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
        func line(_ corners:[(Double,Double)])->[CGPoint] {
            // Draw evenly spaced points like a real contact stream.
            var points=[CGPoint]()
            for (a,b) in zip(corners,corners.dropFirst()) {
                for i in 0...20 {
                    let u=Double(i)/20
                    points.append(CGPoint(x:a.0+(b.0-a.0)*u,y:a.1+(b.1-a.1)*u))
                }
            }
            return points
        }
        for g in Glyph.allCases {
            for degrees in [-20.0,-15,-10,-5,5,10,15,20] {
                let tilted = Strokes.turned(g.example.map{CGPoint(x:$0.x*2.5,y:$0.y*2.5)},degrees)
                precondition(Strokes.recognize(tilted)==g,"\(g.rawValue) tilted \(degrees)")
                passed += 1
            }
            for degrees in [-45.0,45,90,180] where g != .circle {
                precondition(Strokes.recognize(Strokes.turned(g.example.map{CGPoint(x:$0.x*2.5,y:$0.y*2.5)},degrees)) != g,"\(g.rawValue) turned \(degrees)")
                passed += 1
            }
        }
        for square in [[(0.0,0.0),(200,0),(200,200),(0,200),(0,0)],[(100,0),(200,0),(200,200),(0,200),(0,0),(100,0)],[(0,0),(0,160),(240,160),(240,0),(0,0)]] {
            for degrees in [0.0,-15,15,30,45] {
                precondition(Strokes.recognize(Strokes.turned(line(square),degrees)) != .circle,"square \(degrees)")
                passed += 1
            }
        }
        // Uneven, oval and overlapping circles still count.
        for wobble in [0.0,0.05,0.1] {
            for sweep in [345.0,360,395] {
                for width in [0.7,1.0,1.4] {
                    let round = (0...60).map { (i:Int)->CGPoint in
                        let t:Double = 0.7+Double(i)/60*sweep*Double.pi/180
                        let bumps:Double = wobble*sin(2*t+1)+wobble/2*sin(3*t)
                        let r:Double = 100*(1+bumps)
                        return CGPoint(x:r*cos(t)*width,y:r*sin(t))
                    }
                    precondition(Strokes.recognize(round) == .circle,"circle \(wobble) \(sweep) \(width)")
                    passed += 1
                }
            }
        }
        print("Passed \(passed+8) gesture checks")
    }
}
