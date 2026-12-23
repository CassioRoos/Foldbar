import AppKit
import SwiftUI

struct ChecksView:View {
    @ObservedObject var model:Foldbar
    @ObservedObject var engine:Engine
    @State private var missing=[String]()
    @State private var overlaps=[String]()
    @State private var checked:Date?
    private var keyIssue:String? {SetupChecks.keyIssue(engine.key1,engine.key2,warning:engine.keyWarning)}
    private var scrollDenied:Bool {
        (engine.layout.left.kind == .scroll || engine.layout.right.kind == .scroll) && !Devices.canScroll
    }
    private func scan() {
        let layout=engine.layout
        overlaps=SetupChecks.overlaps(layout.symbols)
        missing=SetupChecks.missing(layout){target in
            guard let path=target.app ?? target.action.path else {return true}
            if FileManager.default.fileExists(atPath:path),
               target.bundleID == nil || Bundle(path:path)?.bundleIdentifier==target.bundleID {return true}
            return target.bundleID.flatMap{NSWorkspace.shared.urlForApplication(withBundleIdentifier:$0)} != nil
        }
        checked=Date()
    }
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                ProfilePicker(engine:engine)
                Spacer()
                if let checked {Text("Checked "+checked.formatted(date:.omitted,time:.standard)).font(.callout).foregroundStyle(.secondary)}
                Button("Check again"){engine.changeKeys();scan()}
            }
            ScrollView {
                VStack(spacing:12) {
                    card("Global shortcuts",keyIssue ?? (engine.key1 == .off && engine.key2 == .off ? "Both shortcuts are off." : "Icons · "+engine.key1.rawValue+"     Gesture Pad · "+engine.key2.rawValue),keyIssue != nil,"Menu Bar"){model.page=0}
                    card("Symbol conflicts",overlaps.isEmpty ? "No matching paths among the "+String(engine.layout.symbols.count)+" saved symbols.":overlaps.joined(separator:"\n"),!overlaps.isEmpty,"Test symbols"){model.showLibrary()}
                    card("Assigned apps",missing.isEmpty ? "All assigned apps were found on this Mac." : "Choose an app again for "+missing.joined(separator:", "),!missing.isEmpty,"Edit map"){model.showMap()}
                    card("Trackpad",trackpadMessage,scrollDenied || (engine.layout.physical && !TouchSource.shared.available),"Open map"){model.showMap()}
                }
            }
            Text("Shortcuts apply everywhere. The other checks use the selected profile. The symbol check compares saved shapes. Try your own drawing in the library.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.onAppear{scan()}.onChange(of:engine.selectedProfileID){_,_ in scan()}
            .onChange(of:engine.layout){_,_ in scan()}
    }
    private var trackpadMessage:String {
        if scrollDenied {return "Page scroll needs Accessibility access. Other controls work independently."}
        if !engine.hold {return "Hold is off. Use the on-screen Gesture Pad."}
        if !engine.layout.physical {return "Physical zones are off. Holding the trigger draws pointer symbols."}
        if !TouchSource.shared.available {return "Built-in trackpad unavailable. Use the on-screen Gesture Pad."}
        return "Built-in device found. Open the map and move a finger to verify touch input."
    }
    func card(_ title:String,_ body:String,_ problem:Bool,_ link:String,action:@escaping()->Void)->some View {
        HStack(spacing:13) {
            Image(systemName:problem ? "exclamationmark.triangle.fill":"checkmark.circle.fill")
                .font(.title2).foregroundStyle(problem ? Color.orange:.green)
            VStack(alignment:.leading,spacing:5) {
                Text(title).font(.headline)
                Text(body).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Spacer()
            Button(link,action:action)
        }.padding(16).frame(maxWidth:.infinity,minHeight:87)
            .background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:13))
    }
}
