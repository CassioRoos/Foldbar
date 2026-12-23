import Foundation
import CoreGraphics

@main enum LayoutTests {
    static func main() throws {
        var layout = Layout.initial()
        var passed = 0
        func test(_ condition:Bool,_ context:String) {
            precondition(condition,context);passed += 1
        }
        for r in [0.16,0.19,0.26] {
            layout.band = r
            for n in 0..<8 {
                let p = CGPoint(x:layout.rail+(CGFloat(n%4)+0.5)*(1-2*layout.rail)/4,y:n<4 ? r*0.5 : 1-r*0.5)
                var gesture = Interaction(layout:layout)
                gesture.move(p)
                test(gesture.zone == .button(n),"zone")
                test(gesture.result?.0 == Layout.name(n),"correct action")
                gesture.move(CGPoint(x:p.x+0.10,y:p.y))
                test(gesture.result == nil,"moving cancels tap")
                var multi = Interaction(layout:layout)
                multi.move(p); multi.lifted = true; multi.move(p)
                test(multi.result == nil,"repeat tap")
            }
            test(layout.region(.init(x:1,y:1)) == .edge(false),"lower right")
            test(layout.region(.zero) == .edge(true),"upper left")
            for isLeft in [true,false] {
                for inverted in [true,false] {
                    layout.left.inverted = inverted
                    layout.right.inverted = inverted
                    var swipe = Interaction(layout:layout)
                    let x:CGFloat = isLeft ? 0.04 : 0.95
                    swipe.move(.init(x:x,y:0.6))
                    swipe.startValue = 0.5
                    swipe.move(.init(x:x,y:0.59))
                    test(swipe.change()==nil,"dead zone")
                    swipe.move(.init(x:x,y:0.4))
                    let (strip,value) = swipe.change()!
                    test(strip == (isLeft ? .volume : .brightness),"side")
                    test(abs(value - (inverted ? 0.3 : 0.7)) < 0.001,"direction")
                    swipe.move(.init(x:0.45,y:0.01))
                    test(swipe.zone == .edge(isLeft) && swipe.result == nil,"edge lock")
                }
            }
        }
        layout.left.kind = .off
        var mute = Interaction(layout:layout)
        mute.move(.init(x:0.03,y:0.55));mute.startValue = 0.5
        mute.move(.init(x:0.03,y:0.3));test(mute.change()==nil,"off edge")
        for shape in Glyph.allCases {
            var gesture = Interaction(layout:layout)
            for p in shape.example {
                gesture.move(.init(x:0.32+p.x/320,y:0.31+p.y/265))
            }
            test(gesture.result?.0 == shape.rawValue,"shape "+shape.rawValue)
        }
        for raw in [[CGPoint.zero,CGPoint(x:200,y:0),CGPoint(x:200,y:100)],
                    [CGPoint(x:0,y:100),.zero,CGPoint(x:250,y:100),CGPoint(x:250,y:0)]] {
            var edited=layout
            let points=Strokes.sample(raw).map{CGPoint(x:$0.x*100,y:$0.y*100)}
            edited.symbols.append(SymbolModel(id:"saved",name:"Custom",points:points))
            let reloaded=try JSONDecoder().decode(Layout.self,from:JSONEncoder().encode(edited))
            test(reloaded.match(raw)?.id=="saved","replay non-square custom gesture")
        }
        let letter = [CGPoint.zero,CGPoint(x:0,y:100),CGPoint(x:100,y:0),CGPoint(x:100,y:100)]
        layout.symbols.append(SymbolModel(id:"new",name:"N",points:letter))
        test(layout.match(letter)?.name=="N","custom")
        layout.symbols[0].target = Destination(app:"/System/Applications/Notes.app",bundleID:"com.apple.Notes")
        layout.buttons[6] = Destination(action:.mute)
        let saved = try JSONEncoder().encode(layout)
        let restored = try JSONDecoder().decode(Layout.self,from:saved)
        test(restored == layout && restored.valid,"persistence")
        var frame = [UInt32](repeating:0,count:24)
        frame[5]=4;frame[8]=Float(0.125).bitPattern;frame[9]=Float(0.875).bitPattern
        frame.withUnsafeBytes { bytes in
            if case .point(let p) = Contact.decode(bytes.baseAddress,1) {
                test(layout.region(p) == .edge(true),"hardware coordinates")
            } else {fatalError("point decoding")}
            if case .cancel = Contact.decode(bytes.baseAddress,2) {passed += 1} else {fatalError("two fingers")}
        }
        let initial = Layout.initial()
        test(initial.buttons[0].title == "Screenshot area","area action")
        test(try JSONDecoder().decode(Intent.self, from:Data("\"Screenshot toolbar\"".utf8)) == .capture,"legacy capture")
        let size = CGSize(width:688,height:322)
        for band in [0.16,0.19,0.26] {
            for rail in [0.10,0.14,0.22] {
                var model = initial
                model.band = band; model.rail = rail
                for isLeft in [true,false] {
                    for step in 0...100 {
                        let y = Double(step)/100
                        for x in isLeft ? [0,rail/2,rail-0.00001] : [1-rail,1-rail/2,1] {
                            let point = CGPoint(x:x,y:y)
                            test(model.region(point) == .edge(isLeft),"whole edge")
                        }
                    }
                    for firstY in [0.0,1.0] {
                        var gesture = Interaction(layout:model)
                        let x = isLeft ? 0.01 : 0.99
                        gesture.move(CGPoint(x:x,y:firstY))
                        gesture.startValue = 0.5
                        gesture.move(CGPoint(x:x,y:1-firstY))
                        let value = gesture.change()
                        test(value?.0 == (isLeft ? .volume : .brightness),"corner swipe")
                        test(value?.1 == (firstY == 1 ? 1 : (isLeft ? 0 : 0.05)),"full range")
                        test(gesture.result == nil && !gesture.cancelled,"no button at corners")
                    }
                }
                for n in 0...3 {
                    let x = rail+Double(n)*(1-2*rail)/4
                    test(model.region(.init(x:x,y:0)) == .button(n),"top boundary")
                    test(model.region(.init(x:x,y:1)) == .button(4+n),"bottom boundary")
                }
                let zones:[Layout.Zone] = (0..<8).map{.button($0)} + [.center,.edge(true),.edge(false)]
                for zone in zones {
                    let box = model.zoneRect(zone,size:size)
                    for pos in [CGPoint(x:box.minX+1,y:box.minY+1),CGPoint(x:box.midX,y:box.midY),CGPoint(x:box.maxX-1,y:box.maxY-1)] {
                        let normalized = CGPoint(x:pos.x/size.width,y:pos.y/size.height)
                        let sample = MapSample(.point(normalized))
                        test(model.region(sample.point!) == zone,"map geometry")
                    }
                }
            }
        }
        test(MapSample(.lifted).point == nil,"clear marker on lift")
        test(MapSample(.cancel).point == nil && MapSample(.cancel).multiple,"cancel marker on multitouch")
        for i in 0...10 {
            frame[8]=Float(Double(i)/10).bitPattern
            frame[9]=Float(Double(10-i)/10).bitPattern
            let contact = frame.withUnsafeBytes { Contact.decode($0.baseAddress,1)! }
            let current = MapSample(contact).point!
            test(abs(current.x-current.y)<0.00001,"y orientation")
            test(initial.zoneRect(initial.region(current),size:size).insetBy(dx:-5,dy:-5).contains(CGPoint(x:current.x*size.width,y:current.y*size.height)),"projected marker")
        }
        test(AwakeTime.presets == [1,5,10,15,30,60,120,300,-1],"presets")
        for n in AwakeTime.presets {test(AwakeTime.valid(n) && !AwakeTime.name(n).isEmpty,"valid duration")}
        for value in ["0","-1","10081","3.4","abc",""] {test(AwakeTime.custom(value)==nil,"invalid custom")}
        test(AwakeTime.custom(" 75 ")==75 && AwakeTime.custom("10080")==10080,"custom")
        test(AwakeTime.remaining(18000)=="5:00:00","timer hours")
        test(AwakeTime.remaining(3600)=="1:00:00","one hour")
        test(AwakeTime.remaining(3599)=="59:59","under one hour")
        test(AwakeTime.remaining(-1)=="00:00","deadline")
        for left in [true,false] {
            for reverse in [true,false] {
                var model = initial
                let side = Edge(kind:.scroll,inverted:reverse,gain:1)
                if left {model.left=side} else {model.right=side}
                let x = left ? 0.0 : 1.0
                var action = Interaction(layout:model)
                action.move(CGPoint(x:x,y:1))
                action.move(CGPoint(x:x,y:0.997))
                test(action.scrollPixels()==0,"scroll dead zone")
                action.move(CGPoint(x:x,y:0.9))
                test(action.scrollPixels()==(reverse ? -120:120),"direction")
                test(action.scrollPixels()==0,"no duplicate scroll")
                action.move(CGPoint(x:x,y:0.85))
                test(action.scrollPixels()==(reverse ? -60:60),"incremental scroll")
                action.move(CGPoint(x:x,y:0.95))
                test(action.scrollPixels()==(reverse ? 120:-120),"reverse swipe")
                action.startValue=0.5
                test(action.change()==nil && action.result==nil,"scroll isolated from level and buttons")
                action.cancelled=true
                action.move(CGPoint(x:x,y:0))
                test(action.scrollPixels()==0,"cancel scrolling")
                let data = try JSONEncoder().encode(model)
                test(try JSONDecoder().decode(Layout.self,from:data)==model,"scroll coding")
            }
        }
        var assigned = Layout.initial()
        assigned.rail=0.16; assigned.band=0.16
        assigned.buttons[3] = Destination(action:.chat)
        assigned.buttons[7] = Destination(action:.claude)
        for i in [3,7] {
            var gesture = Interaction(layout:assigned)
            gesture.move(.init(x:0.755,y:i==3 ? 0.08:0.92))
            test(gesture.result?.1.action == (i==3 ? .chat : .claude),"right column target")
            test(gesture.zone == .button(i),"right column hit")
        }
        test(assigned.region(.init(x:0.90,y:0.08)) == .edge(false),"brightness takes top corner")
        test(try JSONDecoder().decode(Intent.self,from:Data("\"ChatGPT\"".utf8)) == .chat,"saved ChatGPT app identifier")
        assigned.buttons[3] = Destination(action:.chatWeb)
        let roundtrip = try JSONDecoder().decode(Layout.self,from:JSONEncoder().encode(assigned))
        test(roundtrip.buttons[3].action == .chatWeb,"independent web selection")
        print("Passed \(passed) zone, strip, symbol, persistence and contact checks")
    }
}
