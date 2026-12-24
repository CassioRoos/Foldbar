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

// Gesture controls stay on the map page. The current mode and the startup mode are separate choices.
struct GestureModes:View {
    @ObservedObject var engine:Engine
    var body:some View {
        HStack(spacing:8) {
            ModePicker(engine:engine)
            Text("At launch").font(.callout).foregroundStyle(.secondary).fixedSize().accessibilityHidden(true)
            Picker("At launch",selection:$engine.practiceAtLaunch) {
                Text("Practice").tag(true)
                Text("Live").tag(false)
            }.labelsHidden().frame(width:91).help("Choose the mode Foldbar starts in. The current mode stays the same.")
        }
    }
}

struct SettingsView:View {
    @ObservedObject var model:Foldbar
    @ObservedObject var engine:Engine
    @State private var customMinutes = "45"
    @State private var confirmQuit = false
    @State private var compact = false
    let tabs = ["Menu Bar","Setup Check","Keep Awake","Activity","Trackpad Map","System Stats"]
    let icons = ["menubar.rectangle","checkmark.circle","cup.and.saucer","bell.badge","map","chart.xyaxis.line"]
    let notes = ["Choose how to reveal and hide your icons.","Check the divider, shortcuts, gestures and app assignments.","Choose a duration and what stays awake.","Local events from tasks, timers and stat alerts.","Touch to preview. Click to edit.","Choose what appears next to the arrow."]
    var body:some View {
        HStack(spacing:0) {
            sidebar
            Divider()
            VStack(spacing:12) {
                header.padding(.horizontal,26)
                // Pages share one scroll view, so the header and footer stay in reach in a small window.
                ScrollView {
                    VStack(alignment:.leading,spacing:14) {page}
                        .frame(maxWidth:.infinity,alignment:.topLeading).padding(.horizontal,26)
                }.scrollBounceBehavior(.basedOnSize).id(model.page)
                VStack(spacing:12) {
                    Divider()
                    footer
                }.padding(.horizontal,26)
            }.padding(.top,8).padding(.bottom,14).frame(maxWidth:.infinity)
                .onGeometryChange(for:Bool.self){$0.size.width<690} action:{compact=$0}
        }.frame(minWidth:840,idealWidth:942,maxWidth:.infinity,minHeight:520,idealHeight:700,maxHeight:.infinity)
            .alert("Quit Foldbar and end Keep Awake?",isPresented:$confirmQuit) {
                Button("Cancel",role:.cancel){}
                Button("Quit Foldbar",role:.destructive){model.quit()}
            } message:{Text("A Keep Awake session is running. Quitting ends it, and your Mac can go to sleep again.")}
    }
    private var sidebar:some View {
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:6) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:38,height:38).accessibilityHidden(true)
                Text("Foldbar").font(.system(size:18,weight:.bold))
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Dev").font(.caption).foregroundStyle(.secondary)
            }.padding(.bottom,17)
            ForEach([0,5,2,3,4,1],id:\.self) { i in
                let selected = model.page == i
                let urgent = engine.latest?.isUrgent == true
                Button {model.page = i} label:{
                    HStack(spacing:10) {
                        Image(systemName:icons[i]).frame(width:20).foregroundStyle(selected ? Color.white : Color.blue).accessibilityHidden(true)
                        Text(tabs[i]).fontWeight(.medium)
                        Spacer()
                        if i == 3 && !engine.notices.isEmpty {
                            // The shape changes with the color.
                            Image(systemName:urgent ? "exclamationmark.triangle.fill" : "circle.fill")
                                .font(.system(size:urgent ? 11 : 7)).foregroundStyle(selected ? Color.white : urgent ? .red : .orange)
                                .accessibilityLabel(urgent ? "Failure or critical alert" : "New event")
                        }
                    }.padding(.horizontal,10).frame(height:35).contentShape(Rectangle())
                        .background(selected ? Color.blue : Color.clear,in:RoundedRectangle(cornerRadius:10))
                }.buttonStyle(.plain).foregroundStyle(selected ? Color.white : Color.primary)
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer(minLength:8)
            if engine.active {
                Label {Text(engine.awakeText).monospacedDigit()} icon:{Image(systemName:"cup.and.saucer.fill").foregroundStyle(.green)}
                    .font(.caption).padding(.leading,6).accessibilityLabel("Keep Awake · "+engine.awakeText)
            }
            BackupSettings(model:model).padding(.horizontal,5)
            UpdateButton(checker: model.updates.checker, open: model.updates.show)
            Button("Quit Foldbar") {
                if engine.active {confirmQuit=true} else {model.quit()}
            }.buttonStyle(.plain).foregroundStyle(.secondary).padding(8)
        }.padding(.horizontal,12).padding(.top,14).padding(.bottom,15).frame(width:185).background(.quaternary.opacity(0.5))
    }
    private var heading:some View {
        VStack(alignment:.leading,spacing:3) {
            HStack(spacing:9) {
                Text(tabs[model.page]).font(.system(size:23,weight:.semibold)).accessibilityAddTraits(.isHeader)
                if model.page==4 && engine.practice {
                    Text("Practice").font(.callout.weight(.medium)).padding(.horizontal,9).padding(.vertical,3)
                        .background(Color.blue.opacity(0.17),in:Capsule()).fixedSize()
                        .help("Gestures only preview. Choose Go Live to run your assignments.")
                }
            }
            Text(notes[model.page]).foregroundStyle(.secondary)
        }
    }
    private var mapControls:some View {
        HStack {
            LiveStatus(map:engine.tracker.map,layout:engine.layout)
            if compact {Spacer()}
            Button("Open Gesture Pad") {engine.tracker.pad()}
            if engine.practice {
                Button("Go Live") {engine.practice = false}.buttonStyle(.borderedProminent)
                    .help("End Practice. Gestures run your assignments.")
            }
        }
    }
    private var header:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                heading
                Spacer()
                if model.page==4 && !compact {mapControls}
                if model.page==5 {Button("Open dashboard") {model.openDashboard()}}
                if model.page==0 {Button(model.folded ? "Show icons" : "Hide icons") {model.toggleFromMenu()}.buttonStyle(.borderedProminent)}
            }.frame(minHeight:48)
            if model.page==4 && compact {mapControls}
        }
    }
    @ViewBuilder private var page:some View {
        switch model.page {
        case 1: ChecksView(model:model,engine:engine)
        case 2: awake
        case 3: ActivitySettings(engine:engine,meter:model.monitor,stats:{model.page=5},awake:{model.page=2})
        case 4: TrackpadMap(engine:engine,libraryOpen:$model.libraryOpen)
        case 5: StatsSettings(meter:model.monitor)
        default: basics
        }
    }
    private var gestureHint:String {
        if !engine.hold {return "Hold is off. Use Gesture Pad instead."}
        if !engine.layout.physical {return "Pointer mode · Only center symbols respond."}
        if !TouchSource.shared.available {
            return Foldbar.compatibilityNotice == nil ? "Trackpad unavailable. Holds use the pointer." : "No trackpad gestures on this macOS. Use Gesture Pad."
        }
        return engine.practice ? "Practice · Hold \(engine.layout.trigger) to preview a gesture." : "Live · Hold \(engine.layout.trigger) to run a gesture."
    }
    private var footer:some View {
        VStack(alignment:.leading,spacing:10) {
            if model.page == 4 && compact {GestureModes(engine:engine)}
            HStack {
                // Menu Bar shows its own problems beside the diagram.
                if let warning = model.warning, model.page != 0 {WarningLabel(warning).font(.callout)}
                else if model.page == 4 {PracticeNote(trace:engine.tracker.trace,hint:gestureHint).minimumScaleFactor(0.85)}
                else if model.page==5 {Text("Readings stay on this Mac. Charts show up to 60 samples.").font(.callout).foregroundStyle(.secondary)}
                else {Text("Right-click the arrow for quick controls.").font(.callout).foregroundStyle(.secondary)}
                Spacer(minLength:8)
                if model.page == 4 && !compact {GestureModes(engine:engine)}
                Button("Done") {model.closePanel()}.keyboardShortcut(.defaultAction)
            }
        }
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
    private func step(_ n:Int,_ title:String,_ detail:String)->some View {
        HStack(alignment:.top,spacing:11) {
            Image(systemName:"\(n).circle.fill").font(.title2).foregroundStyle(.blue).accessibilityLabel("Step \(n)")
            VStack(alignment:.leading,spacing:2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
        }.accessibilityElement(children:.combine)
    }
    private func notice(_ text:String)->some View {
        WarningLabel(text).padding(12).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color.orange.opacity(0.13),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(Color.orange.opacity(0.55)))
    }
    var basics:some View {
        VStack(spacing:12) {
            if let text = Foldbar.compatibilityNotice {notice(text)}
            if let text = model.arrangementIssue ?? model.warning {notice(text)}
            if !model.hasFolded {
                card {
                    Text("Hide your first icon").font(.headline).accessibilityAddTraits(.isHeader)
                    step(1,"Find the divider","It’s the thin vertical line to the left of Foldbar’s arrow in your menu bar.")
                    step(2,"Hold left Command and drag an icon to the left of the divider","Use the ⌘ key on the left. The right one is for trackpad gestures.")
                    step(3,"Click the arrow","Icons to the left of the divider hide. Click again to show them.")
                }
            }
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
                    .accessibilityElement(children:.ignore).accessibilityLabel(model.folded ? "Example menu bar with the grouped icons hidden" : "Example menu bar with grouped icons to the left of the divider and the arrow to its right")
                if model.hasFolded {
                    Text("Hold left Command (⌘) and drag icons to the left of the divider in your Mac’s menu bar. Keep the arrow to its right.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }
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
                shortcut("Open Gesture Pad",key:$engine.key2,excluding:engine.key1)
                if !engine.keyWarning.isEmpty {HStack {WarningLabel(engine.keyWarning).font(.callout);Button("Retry"){engine.changeKeys()}}}
            }
            card {
                row("Open at login") {Toggle("Open at login",isOn:Binding(get:{model.login},set:{model.changeLogin($0)})).toggleStyle(.switch)}
                row("Individual app switches") { Button("macOS Menu Bar Settings…"){model.systemSettings()} }
            }
        }
    }
    @ViewBuilder var awake:some View {
        card {
            HStack(spacing:14) {
                Image(systemName:engine.active ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .font(.system(size:32)).foregroundStyle(engine.active ? Color.green:Color.blue).accessibilityHidden(true)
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
                TextField("Minutes",text:$customMinutes).frame(width:67).textFieldStyle(.roundedBorder).accessibilityLabel("Custom minutes")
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
