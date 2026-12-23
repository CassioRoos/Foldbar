import Foundation
import Carbon.HIToolbox

enum BindingKey: String, CaseIterable {
    case b = "⌃⌥B", space = "⌃⌥Space", m = "⌃⌥M", g = "⌃⌥G", j = "⌃⌥J", off = "Off"
    var code: Int {
        switch self {
        case .b: kVK_ANSI_B
        case .space: kVK_Space
        case .m: kVK_ANSI_M
        case .g: kVK_ANSI_G
        case .j: kVK_ANSI_J
        case .off: 0
        }
    }
}

enum Signal: String, CaseIterable {
    case job = "Terminal job finished", error = "Terminal job failed", shortcut = "Shortcut finished"
    case reminder = "Keep Awake ending soon"
    case awake = "Keep Awake timer expired", test = "Test dot", warning = "Stat warning", critical = "Critical stat"
    var isUrgent:Bool {self == .error || self == .critical}
    var icon:String {
        switch self {
        case .job,.error:"terminal"
        case .shortcut:"square.stack.3d.up"
        case .awake:"cup.and.saucer"
        case .reminder:"bell.badge"
        case .test:"bell.badge"
        case .warning,.critical:"chart.xyaxis.line"
        }
    }
    static let external = ["job":Signal.job,"error":.error,"shortcut":.shortcut]
    // Accept old external names as well as the current CLI's stable tokens.
    static func received(_ value:String?)->Signal? {
        guard let value else {return nil}
        if let type=external[value] {return type}
        switch value {
        case "Job finished":return .job
        case "Job failed":return .error
        case "Shortcut finished":return .shortcut
        default:return nil
        }
    }
}
struct Notice: Identifiable {
    let id = UUID()
    let date = Date()
    let kind: Signal
    var detail:String? = nil
    var title:String {detail ?? kind.rawValue}
}
let signalName = Notification.Name("io.github.CassioRoos.Foldbar.completed.v2")

struct ActivityCommands {
    var resources:String
    var executable:String
    private func quoted(_ s:String)->String {"'"+s.replacingOccurrences(of:"'",with:"'\\''")+"'"}
    var wrapper:String {resources+"/after-job"}
    var terminal:String {quoted(wrapper)+" sleep 5"}
    var shortcut:String {quoted(executable)+" --signal shortcut"}
    static var local:Self {
        Self(resources:Bundle.main.bundlePath+"/Contents/Resources",executable:Bundle.main.executablePath ?? "")
    }
}
