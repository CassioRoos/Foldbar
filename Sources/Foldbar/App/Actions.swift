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
        case .chat: "/Applications/ChatGPT.app"
        case .claude: "/Applications/Claude.app"
        default: nil
        }
    }
}
