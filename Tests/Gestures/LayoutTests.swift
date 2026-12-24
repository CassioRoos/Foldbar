import Foundation
import CoreGraphics

// Keeps test settings in memory, so runs leave no preference files behind.
final class MemoryDefaults:UserDefaults {
    private var values=[String:Any]()
    override func object(forKey key:String)->Any? {values[key]}
    override func data(forKey key:String)->Data? {values[key] as? Data}
    override func bool(forKey key:String)->Bool {values[key] as? Bool ?? false}
    override func set(_ value:Any?,forKey key:String) {values[key]=value}
    override func set(_ value:Bool,forKey key:String) {values[key]=value}
    override func removeObject(forKey key:String) {values[key]=nil}
}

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
        holds(test)
        strokes(test)
        try storage(test)
        shortcuts(test)
        print("Passed \(passed) zone, strip, symbol, persistence, contact, hold and shortcut checks")
    }

    typealias Check = (Bool,String)->Void

    // Steps a hold that starts at time 100. Key and click times are absolute.
    static func holds(_ test:Check) {
        var gate = HoldGate()
        func step(_ time:Double,down:Bool = true,others:Bool = false,key:Double = 90,click:Double = 90,pressed:Double = 100,pad:Bool = false)->HoldGate.Step {
            gate.step(.init(now:time,down:down,others:others,modifierAge:time-pressed,keyAge:time-key,clickAge:time-click,padOpen:pad,delay:0.32))
        }
        test(step(99,down:false) == .idle && gate.idle,"no trigger")
        test(step(100.05) == .waiting && gate.since == 100,"count from the real press")
        test(step(100.31) == .waiting && step(100.33) == .armed,"delay")
        test(step(100.4,click:100.39) == .armed,"tap to click keeps a gesture")
        test(step(100.5,down:false) == .released(cancelled:false) && gate.idle,"release")

        test(step(100.05,key:100.02) == .blocked,"key pressed before the first poll")
        test(step(101,key:100.02) == .blocked,"a shortcut stays blocked while held")
        test(step(101.1,down:false,key:100.02) == .released(cancelled:true),"shortcut release")
        test(step(102,key:101.9,pressed:102) == .waiting,"typing before the hold is fine")
        test(step(102.2,click:102.1,pressed:102) == .blocked,"click before arming")
        gate.reset()
        test(step(100.4) == .waiting && step(100.7) == .armed,"a late first poll adds at most 0.1 s")
        test(step(100.8,key:100.75) == .blocked && !gate.expired,"key during a gesture")
        gate.reset()
        test(step(100) == .waiting && step(100.4) == .armed && step(110.2) == .blocked && gate.expired,"time limit")
        gate.reset()
        test(step(100,others:true) == .blocked,"other modifier or button")
        gate.reset()
        test(step(100,pad:true) == .blocked,"pad open")
        gate.reset()
        gate.block()
        test(!gate.idle && step(100) == .blocked,"held through wake")
        test(step(100.4,down:false) == .released(cancelled:true) && gate.idle,"release after wake")
        test(step(100) == .waiting && step(100.4) == .armed && step(100.5,down:false,key:100.45) == .released(cancelled:true),"key just before release")
    }

    static func strokes(_ test:Check) {
        let layout = Layout.initial()
        func slide(_ points:[CGPoint],_ layout:Layout = .initial())->Interaction {
            var stroke = Interaction(layout:layout)
            stroke.startValue = 0.5
            for p in points {stroke.move(p)}
            return stroke
        }
        var across = slide([.init(x:0.05,y:0.5),.init(x:0.08,y:0.5),.init(x:0.12,y:0.49)])
        test(across.cancelled && across.change() == nil,"horizontal movement cancels a strip")
        var diagonal = slide([.init(x:0.05,y:0.5),.init(x:0.08,y:0.46)])
        test(diagonal.change() == nil && !diagonal.cancelled,"undecided movement writes nothing")
        diagonal.move(.init(x:0.08,y:0.3))
        test(diagonal.change()?.0 == .volume,"mostly vertical movement locks")
        diagonal.move(.init(x:0.4,y:0.3))
        test(!diagonal.cancelled,"locked strip ignores sideways drift")
        test(diagonal.rollback?.0 == .volume && diagonal.rollback?.1 == 0.5,"restore the starting level")
        diagonal.lifted = true
        test(diagonal.rollback == nil,"lifting keeps the new level")
        test(slide([.init(x:0.05,y:0.5)]).rollback == nil,"nothing to restore")
        // Angles from vertical, in physical distance.
        for (degrees,accepted) in [(0.0,true),(20,true),(35,true),(50,false),(80,false)] {
            var stroke = slide((0...20).map {
                let length = Double($0)*0.01, angle = degrees * .pi/180
                return CGPoint(x:0.02+length*sin(angle)/1.5,y:0.6-length*cos(angle))
            })
            test((stroke.change() != nil) == accepted && stroke.cancelled != accepted,"slide at \(degrees) degrees")
        }
        var scrolling = layout
        scrolling.left.kind = .scroll
        var page = slide([.init(x:0.05,y:0.5),.init(x:0.11,y:0.5)],scrolling)
        test(page.cancelled && page.scrollPixels() == 0,"horizontal movement cancels scrolling")
        page = slide([.init(x:0.05,y:0.5),.init(x:0.05,y:0.4)],scrolling)
        test(page.scrollPixels() == 120 && page.rollback == nil,"scrolling has no level")
        scrolling.left.kind = .off
        test(!slide([.init(x:0.05,y:0.5),.init(x:0.14,y:0.5)],scrolling).cancelled,"off strip stays off")

        let place = CGPoint(x:0.5,y:0.5)
        var resting = Interaction(layout:layout)
        test(!resting.admits(.point(place)) && !resting.admits(.cancel),"resting finger")
        test(resting.admits(.lifted) && resting.admits(.point(place)),"lift, then draw")
        var landing = Interaction(layout:layout)
        test(landing.admits(.touch(place)) && landing.admits(.point(place)) && landing.admits(.cancel),"new contact")
        var frame = [UInt32](repeating:0,count:24)
        frame[8]=Float(0.5).bitPattern;frame[9]=Float(0.5).bitPattern
        for state in 0...8 {
            frame[5]=UInt32(state)
            let contact = frame.withUnsafeBytes {Contact.decode($0.baseAddress,1)}
            let expected:Bool
            switch contact {
            case .touch(let p): expected = state == 3 && p == place
            case .point(let p): expected = state == 4 && p == place
            case .lifted: expected = (5...7).contains(state)
            case .cancel: expected = false
            case nil: expected = [0,1,2,8].contains(state)
            }
            test(expected,"contact state \(state)")
        }
        test(MapSample(.touch(place)).point == place,"a new contact shows on the map")
        test(Strokes.extent([]) == 0 && Strokes.extent([place]) == 0,"no travel")
        test(Strokes.extent([.zero,.init(x:5,y:30),.init(x:2,y:1)]) == 30,"travel")
    }

    static func storage(_ test:Check) throws {
        let defaults = MemoryDefaults()
        let spare = Layout.key+".unreadable"
        var layout = Layout.initial()
        layout.buttons[2] = Destination(action:.mute)
        layout.buttons[5] = Destination(app:"/Applications/Test.app",bundleID:"test.app")
        layout.symbols[1].target = Destination(action:.playback)
        layout.symbols.append(SymbolModel(id:"mine",name:"Mine",points:Strokes.sample([.zero,.init(x:0,y:100),.init(x:100,y:0),.init(x:100,y:100)]).map{.init(x:$0.x*100,y:$0.y*100)}))
        layout.left.gain = 1.5
        layout.delay = 0.5
        layout.trigger = "Right ⌥"
        let saved = try JSONSerialization.jsonObject(with:JSONEncoder().encode(layout)) as! [String:Any]
        // Returns the restored layout and whether the original was set aside.
        func load(_ change:(inout [String:Any])->Void) throws ->(Layout,Bool) {
            var json = saved
            change(&json)
            let data = try JSONSerialization.data(withJSONObject:json)
            defaults.removeObject(forKey:spare)
            defaults.set(data,forKey:Layout.key)
            let value = Layout.restore(defaults)
            let copy = defaults.data(forKey:spare)
            test(copy == nil || copy == data,"the copy matches the original")
            test(defaults.data(forKey:Layout.key) == data,"restoring never overwrites")
            test(value.valid,"restored layout is usable")
            return (value,copy != nil)
        }
        test(Layout.restore(defaults) == .initial() && defaults.data(forKey:spare) == nil,"first launch")
        test(try load{_ in} == (layout,false),"unchanged")
        var expected = layout
        expected.delay = Layout().delay
        test(try load{$0["delay"]=nil} == (expected,false),"missing setting uses its default")
        for bad in [0.01,5.0] {test(try load{$0["delay"]=bad} == (expected,true),"repair delay")}
        test(try load{$0["delay"]="slow"} == (expected,true),"unreadable delay")
        expected = layout;expected.trigger = Layout().trigger
        test(try load{$0["trigger"]="Left ⌘"} == (expected,true),"repair trigger")
        expected = layout;expected.band = Layout().band
        test(try load{$0["band"]=0.9} == (expected,true),"repair band")
        expected = layout;expected.buttons[2] = Destination()
        test(try load{
            var list=$0["buttons"] as! [Any];list[2]=["action":"Teleport"];$0["buttons"]=list
        } == (expected,true),"unknown action turns off one button")
        test(try load{
            var list=$0["buttons"] as! [Any];list[2]=7;$0["buttons"]=list
        } == (expected,true),"damaged button")
        expected = layout;expected.symbols[1].target = Destination()
        test(try load{
            var list=$0["symbols"] as! [[String:Any]];list[1]["target"]=["action":"Teleport"];$0["symbols"]=list
        } == (expected,true),"unknown symbol action")
        test(try load{
            var list=$0["symbols"] as! [[String:Any]];list[1]["target"]=nil;$0["symbols"]=list
        } == (expected,false),"symbol without an assignment")
        expected = layout;expected.symbols.removeLast()
        test(try load{
            var list=$0["symbols"] as! [[String:Any]];list[5]["points"]="?";$0["symbols"]=list
        } == (expected,true),"drop one damaged symbol")
        expected = layout;expected.left.kind = .off
        test(try load{
            var edge=$0["left"] as! [String:Any];edge["kind"]="Zoom";$0["left"]=edge
        } == (expected,true),"unknown strip turns off")
        test(try load{$0["buttons"]=Array(($0["buttons"] as! [Any]).prefix(3))}.0.buttons.count == 8,"short button list")
        test(try load{$0["future"]=["a":1]} == (layout,false),"ignore settings from a newer version")
        let junk = Data("not json".utf8)
        defaults.set(junk,forKey:Layout.key)
        test(Layout.restore(defaults) == .initial() && defaults.data(forKey:spare) == junk,"unreadable data is set aside")
        // Backups share the types and must keep rejecting what preferences repair.
        var strict = saved
        strict["delay"] = nil
        let incomplete = try JSONSerialization.data(withJSONObject:strict)
        test((try? JSONDecoder().decode(Layout.self,from:incomplete)) == nil,"decoding stays strict")

        test(StartMode.practice(defaults) && defaults.object(forKey:"practiceAtLaunch") as? Bool == true,"new installs start in Practice")
        defaults.set(false,forKey:"practiceAtLaunch")
        test(!StartMode.practice(defaults),"keep a chosen mode")
        defaults.removeObject(forKey:"practiceAtLaunch")
        defaults.set(true,forKey:"started")
        test(!StartMode.practice(defaults) && defaults.object(forKey:"practiceAtLaunch") == nil,"existing users stay Live")
        test(Intent.chat.path?.hasSuffix(".app") == true && Intent.claude.path?.hasSuffix(".app") == true,"app lookup has a fallback")
        test(Intent.allCases.filter(\.opensApp) == [.notes,.chat,.chatWeb,.claude],"actions that open an app")
    }

    static func shortcuts(_ test:Check) {
        var held = Set<String>(), taken = Set<String>(), log = [String]()
        func change(_ first:String,_ second:String,from active:[UInt32:String])->([UInt32:String],[String]) {
            held = Set(active.values);log = []
            let result = ShortcutPlan.apply([(1,first),(2,second)],over:active,off:"off",claim:{ key,_ in
                guard !taken.contains(key), !held.contains(key) else {return false}
                held.insert(key);log.append("+"+key);return true
            },release:{held.remove($0);log.append("-"+$0)})
            test(held == Set(result.active.values),"registered shortcuts match the saved ones")
            return (result.active,result.refused.map(\.key))
        }
        test(change("b","g",from:[:]) == ([1:"b",2:"g"],[]),"launch")
        test(change("b","g",from:[1:"b",2:"g"]) == ([1:"b",2:"g"],[]) && log.isEmpty,"no change")
        test(change("m","g",from:[1:"b",2:"g"]) == ([1:"m",2:"g"],[]) && log == ["+m","-b"],"claim before releasing")
        test(change("off","g",from:[1:"b",2:"g"]) == ([2:"g"],[]),"turn off")
        test(change("g","b",from:[1:"b",2:"g"]) == ([1:"g",2:"b"],[]),"trade shortcuts")
        test(change("b","b",from:[1:"b",2:"g"]) == ([1:"b",2:"g"],["b"]),"duplicate")
        taken = ["m"]
        test(change("m","g",from:[1:"b",2:"g"]) == ([1:"b",2:"g"],["m"]) && log.isEmpty,"refused change keeps the old shortcut")
        test(change("m","g",from:[:]) == ([2:"g"],["m"]),"refused at launch")
        taken = ["m"]
        test(change("m","b",from:[1:"b",2:"g"]) == ([2:"b"],["m"]),"old shortcut already moved")
    }
}
