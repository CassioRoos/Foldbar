import AppKit
enum Intent: String, Codable, CaseIterable {
    case mission = "Mission Control", capture = "Screenshot toolbar", notes = "Notes", icons = "Toggle icons", awake = "Toggle 30 min awake", chat = "ChatGPT", chatWeb = "ChatGPT Web", claude = "Claude", off = "Disabled"
    case desktop = "Show Desktop", playback = "Play / Pause", mute = "Mute / Unmute"
    case brighter = "Brightness up", dimmer = "Brightness down", louder = "Volume up", quieter = "Volume down", playPad = "Open gesture pad"
    // Keep the original Codable identifier for saved layouts.
    var title:String { self == .chat ? "ChatGPT app" : self == .capture ? "Screenshot area" : self == .awake ? "Toggle Keep Awake" : rawValue }
    var icon:String {
        switch self {
        case .desktop:"macwindow"
        case .playback:"playpause.fill"
        case .mute:"speaker.slash.fill"
        case .mission:"rectangle.3.group"
        case .notes:"note.text"
        case .capture:"camera.viewfinder"
        case .icons:"menubar.rectangle"
        case .awake:"cup.and.saucer.fill"
        case .chatWeb:"globe"
        case .chat,.claude:"bubble.left.fill"
        case .brighter:"sun.max.fill"
        case .dimmer:"sun.min.fill"
        case .louder:"speaker.wave.3.fill"
        case .quieter:"speaker.wave.1.fill"
        case .off:"minus.circle"
        case .playPad:"hand.draw"
        }
    }
    @MainActor var caption:String {
        switch self {
        case .desktop:"Desktop"
        case .playback:"Play / Pause"
        case .mute: Devices.muted == true ? "Unmute" : "Mute"
        case .awake:"Stay awake"
        case .capture:"Select area"
        default:rawValue
        }
    }
    var path: String? {
        switch self {
        case .desktop, .mission: "/System/Applications/Mission Control.app"
        case .notes: "/System/Applications/Notes.app"
        // OpenAI ships its desktop app under two identifiers. Codex.app shares the second one.
        case .chat: Self.installed("ChatGPT",id:"com.openai.chat",sharedID:"com.openai.codex")
        case .claude: Self.installed("Claude",id:"com.anthropic.claudefordesktop")
        default: nil
        }
    }
    private static func installed(_ name:String,id:String,sharedID:String? = nil)->String {
        let usual = "/Applications/"+name+".app"
        if let found = Bundle(path:usual)?.bundleIdentifier, found == id || found == sharedID {return usual}
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:id) {return url.path}
        if let sharedID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:sharedID),
           url.lastPathComponent == name+".app" {return url.path}
        return usual
    }
    // These bring another app forward, so the Gesture Pad doesn't hand focus back first.
    var opensApp:Bool {[.chat,.chatWeb,.claude,.notes].contains(self)}
}

// New installs start in Practice so a first gesture can't surprise anyone.
// People who finished setup before this setting existed stay Live.
enum StartMode {
    static func practice(_ defaults:UserDefaults = .standard)->Bool {
        if defaults.object(forKey:"practiceAtLaunch") == nil && !defaults.bool(forKey:"started") {
            defaults.set(true,forKey:"practiceAtLaunch")
        }
        return defaults.bool(forKey:"practiceAtLaunch")
    }
}

// Release an old shortcut only after its replacement is registered. A refused change
// leaves the old one working. Registration is injected so tests never claim a real key.
enum ShortcutPlan {
    typealias Change<Key> = (id:UInt32,key:Key)
    static func apply<Key:Equatable>(_ wanted:[Change<Key>],over current:[UInt32:Key],off:Key,
                                     claim:(Key,UInt32)->Bool,release:(Key)->Void)->(active:[UInt32:Key],refused:[Change<Key>]) {
        var active = current, freed = [UInt32:Key](), refused = [Change<Key>]()
        let changes = wanted.filter {(active[$0.id] ?? off) != $0.key}
        // Two actions may trade shortcuts, so free the ones that are both leaving and wanted.
        for change in changes {
            guard let old = active[change.id], changes.contains(where:{$0.key == old}) else {continue}
            release(old)
            freed[change.id] = old
            active[change.id] = nil
        }
        for change in changes {
            if change.key != off {
                guard !active.values.contains(change.key), claim(change.key,change.id) else {refused.append(change);continue}
            }
            if let old = active[change.id] {release(old)}
            active[change.id] = change.key == off ? nil : change.key
        }
        for change in refused {
            guard let old = freed[change.id], !active.values.contains(old), claim(old,change.id) else {continue}
            active[change.id] = old
        }
        return (active,refused)
    }
}
