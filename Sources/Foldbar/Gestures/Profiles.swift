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
        guard let data=defaults.data(forKey:key),
              let stored=try? JSONDecoder().decode(Self.self,from:data), stored.valid else {return Self()}
        return stored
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
