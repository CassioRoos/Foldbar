import SwiftUI
import AppKit

struct ModePicker: View {
    @ObservedObject var engine:Engine
    var body:some View {
        Picker("Gesture mode",selection:$engine.practice) {
            Text("Practice").tag(true)
            Text("Live").tag(false)
        }.labelsHidden().pickerStyle(.segmented).frame(width:152)
            .help("Practice previews gestures. Live runs assignments immediately.")
    }
}

struct SettingsView:View {
    @ObservedObject var model:Foldbar
    @ObservedObject var engine:Engine
    @State private var customMinutes = "45"
    let tabs = ["Menu Bar","Setup Check","Keep Awake","Activity","Trackpad Map","System Stats"]
    let icons = ["menubar.rectangle","checkmark.circle","cup.and.saucer","bell.badge","map","chart.xyaxis.line"]
    let notes = ["Choose how to reveal and hide your icons.","Check shortcuts, gesture conflicts and app assignments.","Choose a duration and what stays awake.","Local events from tasks, timers and stat alerts.","Touch to preview. Click to edit.","Choose what appears next to the arrow."]
    var body:some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:5) {
                HStack(spacing:6) {
                    Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:38,height:38)
                    Text("Foldbar").font(.system(size:18,weight:.bold))
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Dev").font(.caption).foregroundStyle(.secondary)
                }.padding(.bottom,17)
                ForEach([4,5,0,2,3,1],id:\.self) { i in
                    Button {model.page = i} label:{
                        HStack(spacing:10) {
                            Image(systemName:icons[i]).frame(width:20).foregroundStyle(model.page == i ? Color.white : Color.blue)
                            Text(tabs[i]).fontWeight(.medium)
                            Spacer()
                            if i == 3 && !engine.notices.isEmpty {Circle().fill(engine.latest?.isUrgent == true ? Color.red : .orange).frame(width:7,height:7)}
                        }.padding(.horizontal,10).frame(height:35).contentShape(Rectangle())
                            .background(model.page == i ? Color.blue : Color.clear,in:RoundedRectangle(cornerRadius:10))
                    }.buttonStyle(.plain).foregroundStyle(model.page == i ? Color.white : Color.primary)
                }
                Spacer()
                VStack(alignment:.leading,spacing:6) {
                    Text("Gesture mode").font(.caption).foregroundStyle(.secondary)
                    ModePicker(engine:engine)
                    HStack {
                        Text("At launch").font(.caption).foregroundStyle(.secondary)
                        Picker("At launch",selection:$engine.practiceAtLaunch) {
                            Text("Practice").tag(true)
                            Text("Live").tag(false)
                        }.labelsHidden().frame(width:91).controlSize(.small)
                    }
                }.padding(.horizontal,4).padding(.bottom,14)
                if engine.active {Label(engine.awakeText,systemImage:"cup.and.saucer.fill").font(.caption).foregroundStyle(.green).padding(.leading,6)}
                BackupSettings(model:model).padding(.horizontal,5)
                UpdateButton(checker: model.updates.checker, open: model.updates.show)
                Button("Quit Foldbar") {model.quit()}.buttonStyle(.plain).foregroundStyle(.secondary).padding(8)
            }.padding(.horizontal,12).padding(.top,45).padding(.bottom,15).frame(width:185).background(.quaternary.opacity(0.5))
            Divider()
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Text(tabs[model.page]).font(.system(size:23,weight:.semibold))
                        Text(notes[model.page]).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.page==4 {LiveStatus(map:engine.tracker.map,layout:engine.layout)}
                    if model.page==4 { Button("Open Gesture Pad") {engine.tracker.pad()} }
                    if model.page==5 {Button("Open dashboard") {model.openDashboard()}}
                    if model.page==0 {Button(model.folded ? "Show icons" : "Hide icons") {model.toggle()}.buttonStyle(.borderedProminent)}
                }.frame(height:52)
                switch model.page {
                case 1: ChecksView(model:model,engine:engine)
                case 2: awake
                case 3: ActivitySettings(engine:engine,meter:model.monitor,stats:{model.page=5},awake:{model.page=2})
                case 4: TrackpadMap(engine:engine,libraryOpen:$model.libraryOpen)
                case 5: StatsSettings(meter:model.monitor)
                default: basics
                }
                Spacer(minLength:0)
                Divider()
                HStack {
                    if let warning = model.warning {Text(warning).foregroundStyle(.orange).font(.caption)}
                    else if model.page == 4 {
                        PracticeNote(trace:engine.tracker.trace,hint:!engine.hold ? "Hold is off. Open Gesture Pad to use the on-screen controls." : !engine.layout.physical ? "Pointer mode · Only center symbols respond to the hold key." : !TouchSource.shared.available ? "Trackpad unavailable. Reconnect or open Gesture Pad." : engine.practice ? "Practice · Hold \(engine.layout.trigger) to preview. Select Live to run actions." : "Live · Hold \(engine.layout.trigger) to use your assignments. Touch alone previews.")
                    }
                    else if model.page==5 {Text("Readings stay on this Mac. Charts show up to 60 samples.").font(.callout).foregroundStyle(.secondary)}
                    else {Text("Right-click the arrow for quick controls.").font(.callout).foregroundStyle(.secondary)}
                    Spacer()
                    if engine.practice {Button("End Practice") {engine.practice = false}.buttonStyle(.borderedProminent)}
                    Button("Done") {model.closePanel()}.keyboardShortcut(.defaultAction)
                }
            }.padding(.horizontal,26).padding(.top,32).padding(.bottom,20).frame(width:756)
        }.frame(width:942,height:700)
    }
    func card<C:View>(@ViewBuilder _ content:()->C) -> some View {
        VStack(alignment:.leading,spacing:11) { content() }
            .padding(15).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color.primary.opacity(0.042),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(Color.primary.opacity(0.06)))
    }
    func row<C:View>(_ title:String, @ViewBuilder control:()->C)->some View {
        HStack { Text(title);Spacer(); control().labelsHidden().fixedSize() }.frame(minHeight:23)
    }
    func shortcut(_ title:String, key:Binding<BindingKey>, excluding:BindingKey)-> some View {
        row(title) {
            Picker(title,selection:Binding(get:{key.wrappedValue},set:{key.wrappedValue=$0;engine.changeKeys()})) {
                ForEach(BindingKey.allCases, id:\.self) { option in
                    Text(option.rawValue).tag(option).disabled(option != .off && option == excluding)
                }
            }
        }
    }
    var basics:some View {
        VStack(spacing:12) {
            card {
                HStack(spacing:14) {
                    Spacer()
                    if !model.folded {
                        HStack(spacing:14) {
                            ForEach(["cloud.fill","bubble.left.fill","headphones"],id:\.self){ Image(systemName:$0) }
                        }.foregroundStyle(.blue).padding(.horizontal,13).frame(height:34).background(.blue.opacity(0.13),in:Capsule())
                        Divider().frame(height:24)
                    }
                    Image(systemName:model.folded ? "chevron.left":"chevron.right").fontWeight(.bold)
                    Image(systemName:"battery.75percent")
                    Image(systemName:"wifi")
                    Image(systemName:"switch.2")
                    Text("9:41").fontWeight(.semibold)
                    Spacer()
                }.font(.system(size:16,weight:.medium)).frame(height:34)
                Text("⌘-drag icons to the left of the divider in your Mac’s menu bar. Keep the arrow to its right.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            card {
                row("Reveal on hover") {Toggle("Reveal on hover",isOn:$engine.hover).toggleStyle(.switch)}
                row("Hide after leaving the menu bar") {
                    Picker("Delay",selection:$model.delay) {
                        Text("Manual").tag(0)
                        ForEach([3,5,10,30],id:\.self){Text("\($0) seconds").tag($0)}
                    }
                }
                Text("In manual mode, a hover preview closes after five seconds.").font(.caption).foregroundStyle(.secondary)
                Divider()
                shortcut("Toggle icons",key:$engine.key1,excluding:engine.key2)
                shortcut("Open gesture pad",key:$engine.key2,excluding:engine.key1)
                if !engine.keyWarning.isEmpty {HStack {Text(engine.keyWarning).font(.caption).foregroundStyle(.orange);Button("Retry"){engine.changeKeys()}}}
            }
            card {
                row("Open at login") {Toggle("Open at login",isOn:Binding(get:{model.login},set:{model.changeLogin($0)})).toggleStyle(.switch)}
                row("Individual app switches") { Button("Menu Bar Settings…"){model.systemSettings()} }
            }
        }
    }
    @ViewBuilder var awake:some View {
        card {
            HStack(spacing:14) {
                Image(systemName:engine.active ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .font(.system(size:32)).foregroundStyle(engine.active ? Color.green:Color.blue)
                VStack(alignment:.leading,spacing:3) {
                    Text(engine.active ? engine.awakeText : "Ready").font(.title2.bold()).monospacedDigit()
                    if let end = engine.deadline {
                        Text("Ends " + end.formatted(date:.abbreviated,time:.shortened)).font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text(engine.keepDisplay ? "Mac and display" : "Mac only").foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if engine.deadline != nil {Button("+15 min") {engine.extendSession()}}
                if engine.active {Button("End session") {engine.keep(0)}}
                else {Button("Start · " + AwakeTime.name(engine.defaultMinutes)){engine.keep(engine.defaultMinutes)}.buttonStyle(.borderedProminent)}
            }.frame(height:47)
        }
        card {
            Text(engine.active ? "Restart session for" : "Start a session").font(.headline)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:8) {
                ForEach(AwakeTime.presets,id:\.self) { n in
                    Button {engine.keep(n)} label:{Text(AwakeTime.name(n)).frame(maxWidth:.infinity)}
                        .controlSize(.large)
                }
            }
            Divider()
            HStack {
                let n = AwakeTime.custom(customMinutes)
                Text("Custom")
                TextField("Minutes",text:$customMinutes).frame(width:67).textFieldStyle(.roundedBorder)
                Text(n == nil ? "Enter 1–10,080 minutes" : "minutes").foregroundStyle(.secondary)
                Spacer()
                Button("Set as default"){if let n {engine.defaultMinutes=n}}.disabled(n == nil)
                Button(engine.active ? "Restart timer" : "Start timer"){if let n {engine.keep(n)}}.disabled(n == nil)
            }
        }
        card {
            row("Default duration for the menu and gestures") {
                Picker("Default duration",selection:$engine.defaultMinutes) {
                    ForEach(AwakeTime.presets,id:\.self) { n in Text(AwakeTime.name(n)).tag(n) }
                    if !AwakeTime.presets.contains(engine.defaultMinutes) {
                        Text(AwakeTime.name(engine.defaultMinutes)).tag(engine.defaultMinutes)
                    }
                }
            }
            ReminderControl(engine:engine)
            row("Keep the display awake too"){Toggle("Keep display awake",isOn:$engine.keepDisplay).toggleStyle(.switch)}
            row("Start a session when Foldbar launches"){Toggle("Start at launch",isOn:$engine.startAwake).toggleStyle(.switch)}
            row("End the session when the Mac goes to sleep"){Toggle("End on sleep",isOn:$engine.endOnSleep).toggleStyle(.switch)}
        }
        Text("Quitting ends this session. Other apps can still keep your Mac awake.").font(.callout).foregroundStyle(.secondary)
    }
}
