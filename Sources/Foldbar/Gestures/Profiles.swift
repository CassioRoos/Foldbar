import Foundation

// A profile is an independent snapshot. Its identity follows the app across moves and updates.
struct AppProfile:Codable,Equatable,Identifiable {
    var bundleID:String
    var name:String
    var layout:Layout
    var id:String {bundleID}
    var valid:Bool {
        !bundleID.isEmpty && bundleID.count<=255 && bundleID != "io.github.CassioRoos.Foldbar"
        && !bundleID.contains(where:{$0.isWhitespace || $0=="/" || $0.isNewline})
        && !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
        && !name.contains(where:{$0.isNewline}) && name.count<=256 && layout.valid
    }
}

struct GestureProfiles:Codable,Equatable {
    static let key="gestureProfiles"
    var apps:[AppProfile]=[]
    var enabled=true
    var valid:Bool {
        Set(apps.map(\.bundleID)).count==apps.count && apps.allSatisfy(\.valid)
    }
    static func restore(_ defaults:UserDefaults = .standard)->Self {
        guard let data=defaults.data(forKey:key) else {return Self()}
        guard let saved=recover(data) else {
            SavedData.setAside(data,key:key,in:defaults)
            return Self()
        }
        if saved.lost {SavedData.setAside(data,key:key,in:defaults)}
        return saved.profiles
    }
    // Drop only a profile that can't be read. The others keep working.
    static func recover(_ data:Data)->(profiles:Self,lost:Bool)? {
        guard let saved=try? JSONSerialization.jsonObject(with:data) as? [String:Any] else {return nil}
        var result=Self()
        var lost=false
        if let value=saved["enabled"] {
            if let on=value as? Bool {result.enabled=on} else {lost=true}
        }
        guard let apps=saved["apps"] else {return (result,lost)}
        guard let apps=apps as? [Any] else {return nil}
        for entry in apps {
            guard let entry=entry as? [String:Any],let id=entry["bundleID"] as? String,let name=entry["name"] as? String,
                  let layout=entry["layout"] as? [String:Any],
                  let raw=try? JSONSerialization.data(withJSONObject:layout),let restored=Layout.recover(raw) else {lost=true;continue}
            let app=AppProfile(bundleID:id,name:name,layout:restored.layout)
            guard app.valid,result.find(id)==nil else {lost=true;continue}
            if restored.lost {lost=true}
            result.apps.append(app)
        }
        return (result,lost)
    }
    func find(_ id:String?)->AppProfile? {
        guard let id else {return nil}
        return apps.first{$0.bundleID==id}
    }
    func resolve(foreground:String?,editing:String?,mapFocused:Bool)->AppProfile? {
        if mapFocused {return find(editing)}
        return enabled ? find(foreground):nil
    }
    mutating func add(_ app:AppProfile) {
        guard app.valid,find(app.bundleID)==nil else {return}
        apps.append(app)
        apps.sort{$0.name.localizedStandardCompare($1.name) == .orderedAscending}
    }
}
