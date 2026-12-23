import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ProfilePicker:View {
    @ObservedObject var engine:Engine
    @State private var error=""
    @State private var confirmDelete=false
    @State private var confirmReset=false

    private var editingOnly:Bool {!engine.profiles.enabled && engine.selectedProfileID != nil}
    private var label:String {
        (editingOnly ? "Map only · " : "Profile · ") + engine.selectedProfileName
    }
    private func entry(_ title:String,_ id:String?)->some View {
        Button {engine.selectProfile(id)} label:{
            if id == engine.selectedProfileID {Label(title,systemImage:"checkmark")}
            else {Text(title)}
        }
    }
    var body:some View {
        Menu {
            Section("Edit a profile") {
                entry("Default",nil)
                ForEach(engine.profiles.apps) { app in
                    entry(app.name,app.id).help(app.bundleID)
                }
            }
            Divider()
            Button("Add application…",action:choose)
            if !engine.profiles.apps.isEmpty {
                Toggle("Switch automatically by app",isOn:Binding(get:{engine.profiles.enabled},set:{engine.switchProfiles($0)}))
                if engine.selectedProfileID != nil {
                    Divider()
                    Button("Reset to default layout…"){confirmReset=true}
                    Button("Remove profile…",role:.destructive){confirmDelete=true}
                }
            }
        } label:{
            Label(label,systemImage:editingOnly ? "pause.circle":"square.stack.3d.up")
                .lineLimit(1).truncationMode(.middle)
        }.frame(width:200).accessibilityLabel(label)
            .help(editingOnly ? "Automatic switching is off. This profile applies only while testing the map." : "Edit a profile here. Outside the map, the foreground app selects its profile or uses Default.")
            .alert("Remove the "+engine.selectedProfileName+" profile?",isPresented:$confirmDelete) {
                Button("Cancel",role:.cancel){}
                Button("Remove",role:.destructive){engine.removeSelectedProfile()}
            } message:{Text("This removes the app’s custom layout, including its symbols. The app will use Default.")}
            .alert("Replace the layout for "+engine.selectedProfileName+"?",isPresented:$confirmReset) {
                Button("Cancel",role:.cancel){}
                Button("Replace",role:.destructive){engine.layout=engine.defaultLayout}
            } message:{Text("Copy the current Default layout, including symbols and assignments. This replaces the app’s customizations.")}
            .alert("Couldn’t add that application",isPresented:Binding(get:{!error.isEmpty},set:{if !$0 {error=""}})) {
                Button("OK"){error=""}
            } message:{Text(error)}
    }
    private func choose() {
        let picker=NSOpenPanel()
        picker.title="Choose an application for a gesture profile"
        picker.message="A new profile starts with a copy of Default. Choosing an existing application opens its profile."
        picker.prompt="Choose"
        picker.allowedContentTypes=[.applicationBundle]
        picker.directoryURL=URL(fileURLWithPath:"/Applications")
        picker.canChooseDirectories=false
        picker.allowsMultipleSelection=false
        guard picker.runModal() == .OK,let url=picker.url else {return}
        guard let id=Bundle(url:url)?.bundleIdentifier,id != Bundle.main.bundleIdentifier else {
            error="Choose an app other than Foldbar with a valid bundle identifier."
            return
        }
        let app=AppProfile(bundleID:id,name:url.deletingPathExtension().lastPathComponent,layout:engine.defaultLayout)
        guard app.valid else {error="Choose a valid macOS app with a bundle identifier.";return}
        engine.addProfile(app)
    }
}
