import AppKit
import SwiftUI

struct ActivitySettings:View {
    @ObservedObject var engine:Engine
    @ObservedObject var meter:Monitor
    let stats:()->Void
    let awake:()->Void
    @State private var setup=false
    private var statStatus:String {
        if meter.isSnoozed {return "Paused · "+meter.snoozeSummary+". Jobs and timers still work."}
        let n=meter.alerts.enabledCount
        if n==0 {return "No active alerts. Set a limit in System Stats → Alerts."}
        return String(n)+(n==1 ? " alert enabled.":" alerts enabled.")+" Snooze pauses only stat alerts."
    }
    private var reminderStatus:String {
        if engine.reminder.leadSeconds==0 {return "Advance reminder off. The switch controls expiry."}
        return "Reminder "+engine.reminder.label+" before the end. The switch controls expiry."
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:5) {
                    Text("What lights up the arrow").font(.headline)
                    Text("The newest event in the list sets the dot. Dismiss events or clear the list to turn it off.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Test dot"){engine.add(.test)}
            }
            VStack(spacing:10) {
                source("terminal","Terminal & Shortcuts","Only jobs you connect using the setup commands.") {
                    Button("Connect & test…"){setup=true}
                    Toggle("Receive connected jobs",isOn:$engine.jobs).labelsHidden().toggleStyle(.switch)
                }
                Divider()
                source("cup.and.saucer","Keep Awake",reminderStatus) {
                    Button("Reminders…",action:awake)
                    Text("Expiry").font(.callout)
                    Toggle("Report timer expiry",isOn:$engine.endings).labelsHidden().toggleStyle(.switch)
                }
                Divider()
                source("chart.xyaxis.line","System stats",statStatus) {
                    SnoozeControl(meter:meter)
                    Button("System Stats…",action:stats)
                }
            }.padding(15).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:14))
            LazyVGrid(columns:[GridItem(.adaptive(minimum:166),spacing:12,alignment:.leading)],alignment:.leading,spacing:6) {
                dot(.orange,"Orange · New event")
                dot(.red,"Red · Failure or critical")
                dot(.blue,"Blue · Practice")
                dot(.green,"Green · Keep Awake")
            }
            Text("Blue and green show only when the list is empty. Foldbar doesn’t read other apps’ notifications.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Text("Recent activity").font(.headline)
                Text("Last 20 events · cleared on quit").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Clear list"){engine.clear()}.disabled(engine.notices.isEmpty)
            }
            VStack(spacing:0) {
                if engine.notices.isEmpty {
                    VStack(spacing:6) {
                        Image(systemName:"bell").font(.title2).foregroundStyle(.secondary)
                        Text("No events yet").fontWeight(.medium)
                        Text("Click Test dot to see an example on the arrow.").foregroundStyle(.secondary)
                    }.padding(.top,18).frame(maxWidth:.infinity)
                }
                ForEach(engine.notices){ item in
                    HStack(spacing:9) {
                        // Urgent rows change shape as well as color.
                        Image(systemName:item.kind.isUrgent ? "exclamationmark.triangle.fill":"circle.fill")
                            .font(.system(size:item.kind.isUrgent ? 12:7)).foregroundStyle(item.kind.isUrgent ? Color.red:.orange).frame(width:14)
                            .accessibilityLabel(item.kind.isUrgent ? "Failure or critical alert":"Event")
                        Image(systemName:item.kind.icon).frame(width:20).accessibilityHidden(true)
                        Text(item.title).lineLimit(2).help(item.title)
                        Spacer()
                        if engine.canExtend(from:item) {
                            Button("Add 15 minutes"){engine.extendSession()}.help("Extend this Keep Awake session by 15 minutes")
                        }
                        Text(item.date,style:.time).monospacedDigit().foregroundStyle(.secondary)
                        Button {
                            engine.notices.removeAll{$0.id==item.id}
                            engine.owner?.render()
                        } label:{Image(systemName:"xmark.circle").foregroundStyle(.secondary)}
                        .buttonStyle(.plain).help("Dismiss this event").accessibilityLabel("Dismiss "+item.title)
                    }.padding(.horizontal,10).padding(.vertical,5)
                }
            }.frame(maxWidth:.infinity)
        }.sheet(isPresented:$setup){ActivitySetup(engine:engine)}
    }
    func source<C:View>(_ icon:String,_ name:String,_ detail:String,@ViewBuilder _ controls:()->C)->some View {
        HStack(spacing:12) {
            Image(systemName:icon).font(.title3).foregroundStyle(.blue).frame(width:25).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:3) {
                Text(name).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            controls()
        }.frame(minHeight:41)
    }
    func dot(_ color:Color,_ name:String)->some View {
        HStack(spacing:6){Circle().fill(color).frame(width:8,height:8).accessibilityHidden(true);Text(name).font(.callout)}
    }
}

extension Engine {
    // Offer more time only on the newest reminder, and only while its timer still runs.
    func canExtend(from item:Notice)->Bool {
        item.kind == .reminder && active && deadline != nil && reminderSent && notices.first{$0.kind == .reminder}?.id==item.id
    }
}

struct ActivitySetup:View {
    @ObservedObject var engine:Engine
    @Environment(\.dismiss) private var dismiss
    @State private var copied=""
    @State private var status=""
    @State private var testing=false
    private var commands:ActivityCommands {.local}
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text("Connect a task").font(.title2.bold())
                Spacer()
                Toggle("Receive events",isOn:$engine.jobs).toggleStyle(.switch).disabled(testing)
            }
            Text("Foldbar must be running. Each connected task sends a result. Its name, command and output stay out of the log.")
                .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            example("Terminal","Paste this example into Terminal. It waits five seconds, then reports success. Replace sleep 5 with your command and its arguments.",commands.terminal)
            example("Shortcuts","Add Run Shell Script as the last action in an Apple shortcut. Paste the line below. It signals success only if the shortcut reaches that step.",commands.shortcut)
            Divider()
            Text("Test the connection").font(.headline)
            Text("These buttons run harmless local examples through the same commands. The failure test intentionally returns an error.").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Button("Job succeeded"){run(.job)}
                Button("Job failed"){run(.error)}
                Button("Shortcut finished"){run(.shortcut)}
            }.disabled(!engine.jobs || testing)
            HStack {
                Text(engine.jobs ? status : "Turn on Receive events to test.").foregroundStyle(.secondary).font(.callout).lineLimit(2)
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width:565)
    }
    func example(_ title:String,_ detail:String,_ command:String)->some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button(copied == title ? "Copied" : "Copy command") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(command,forType:.string)
                    copied=title
                    DispatchQueue.main.asyncAfter(deadline:.now()+2) {if copied==title {copied=""}}
                }.accessibilityLabel("Copy "+title+" command")
            }
            Text(detail).font(.callout).fixedSize(horizontal:false,vertical:true)
            Text(command).font(.system(size:11,design:.monospaced)).textSelection(.enabled)
                .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(13).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:11))
    }
    private func run(_ kind:Signal) {
        guard engine.jobs,!testing else {return}
        let previous=Set(engine.notices.map(\.id))
        let path=kind == .shortcut ? commands.executable:commands.wrapper
        let arguments=kind == .shortcut ? ["--signal","shortcut"] : [kind == .error ? "/usr/bin/false":"/usr/bin/true"]
        testing=true;status="Waiting for Foldbar to receive the result…"
        do {
            _ = try Process.run(URL(fileURLWithPath:path),arguments:arguments)
        } catch {
            status="Couldn’t run the example. Check the installed app."
            testing=false
            return
        }
        Task { @MainActor in
            defer {testing=false}
            for _ in 0..<50 {
                try? await Task.sleep(for:.milliseconds(100))
                if engine.notices.contains(where:{!previous.contains($0.id) && $0.kind==kind}) {
                    status="Received “"+kind.rawValue+"”. Check the "+(kind.isUrgent ? "red":"orange")+" dot."
                    return
                }
            }
            status="No matching event arrived. Try again with one copy of Foldbar running."
        }
    }
}
