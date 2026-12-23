import Foundation

@main enum ProfileTests {
    static func main() throws {
        var count=0
        func test(_ condition:Bool) {precondition(condition);count+=1}
        var profiles=GestureProfiles()
        let a=AppProfile(bundleID:"test.a",name:"Alpha",layout:.initial())
        var b=AppProfile(bundleID:"test.b",name:"Beta",layout:.initial())
        b.layout.left.kind = .scroll
        b.layout.buttons[0]=Destination(action:.notes)
        b.layout.symbols[0].target=Destination(action:.playback)
        b.layout.delay=0.75
        b.layout.trigger="Right ⇧"
        b.layout.physical=false
        profiles.add(b)
        profiles.add(a)
        profiles.add(a)
        test(profiles.apps == [a,b])
        test(profiles.valid)
        test(profiles.find(nil)==nil)
        let candidates:[String?]=[nil,"",a.id,b.id,"test.unknown"]
        for enabled in [true,false] {
            profiles.enabled=enabled
            for focus in [true,false] {
                for foreground in candidates {
                    for editing in candidates {
                        let match=profiles.resolve(foreground:foreground,editing:editing,mapFocused:focus)
                        let id=focus ? editing:enabled ? foreground:nil
                        test(match==(id==a.id ? a:id==b.id ? b:nil))
                    }
                }
            }
        }
        profiles.enabled=true
        let original=profiles
        let saved=try JSONEncoder().encode(profiles)
        let decoded=try JSONDecoder().decode(GestureProfiles.self,from:saved)
        test(decoded==profiles)
        var stroke=Interaction(layout:profiles.find(b.id)!.layout)
        stroke.move(CGPoint(x:0.2,y:0.01))
        profiles.apps[1].layout.buttons[0]=Destination(action:.chat)
        test(profiles.find(a.id)?.layout==a.layout)
        test(stroke.result?.1.action == .notes)
        test(profiles.find(b.id)?.layout.buttons[0].action == .chat)
        test(profiles.find(b.id)?.layout.left.kind == .scroll)
        profiles.apps.append(a)
        test(!profiles.valid)
        profiles=original
        profiles.apps[1].layout.buttons.removeLast()
        test(!profiles.valid)
        for bad in ["","bad id","\n","/Applications","io.github.CassioRoos.Foldbar"] {
            var badApp=a
            badApp.bundleID=bad
            test(!badApp.valid)
        }
        print("Passed \(count) app profile routing, isolation, validation and persistence checks")
    }
}
