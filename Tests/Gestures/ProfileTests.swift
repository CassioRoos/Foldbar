import Foundation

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
        let defaults=MemoryDefaults()
        let spare=GestureProfiles.key+".unreadable"
        test(GestureProfiles.restore(defaults)==GestureProfiles())
        func load(_ change:(inout [String:Any])->Void) throws->(GestureProfiles,Bool) {
            var json=try JSONSerialization.jsonObject(with:saved) as! [String:Any]
            change(&json)
            let data=try JSONSerialization.data(withJSONObject:json)
            defaults.removeObject(forKey:spare)
            defaults.set(data,forKey:GestureProfiles.key)
            let value=GestureProfiles.restore(defaults)
            let copy=defaults.data(forKey:spare)
            test(value.valid && (copy==nil || copy==data) && defaults.data(forKey:GestureProfiles.key)==data)
            return (value,copy != nil)
        }
        func edit(_ json:inout [String:Any],_ index:Int,_ change:(inout [String:Any])->Void) {
            var apps=json["apps"] as! [[String:Any]]
            change(&apps[index])
            json["apps"]=apps
        }
        test(try load{_ in}==(original,false))
        test(try load{$0["enabled"]=nil}==(original,false))
        test(try load{$0["enabled"]=false}.0.enabled==false)
        var one=original
        one.apps=[b]
        test(try load{edit(&$0,0){$0["name"]=nil}}==(one,true))
        test(try load{edit(&$0,0){$0["bundleID"]="bad id"}}==(one,true))
        test(try load{edit(&$0,0){$0["layout"]="?"}}==(one,true))
        one.apps=[a]
        test(try load{edit(&$0,1){$0["bundleID"]=a.id}}==(one,true))
        var fixed=original
        fixed.apps[1].layout.trigger=Layout().trigger
        test(try load{edit(&$0,1){
            var layout=$0["layout"] as! [String:Any];layout["trigger"]="F19";$0["layout"]=layout
        }}==(fixed,true))
        fixed=original
        fixed.apps[1].layout.delay=Layout().delay
        test(try load{edit(&$0,1){
            var layout=$0["layout"] as! [String:Any];layout["delay"]=nil;$0["layout"]=layout
        }}==(fixed,false))
        for junk in ["[]","{\"apps\":3}","nope"] {
            let data=Data(junk.utf8)
            defaults.set(data,forKey:GestureProfiles.key)
            test(GestureProfiles.restore(defaults)==GestureProfiles() && defaults.data(forKey:spare)==data)
        }
        print("Passed \(count) app profile routing, isolation, validation and persistence checks")
    }
}
