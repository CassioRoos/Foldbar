import SwiftUI

struct ReminderControl:View {
    @ObservedObject var engine:Engine
    @State private var showOptions=false
    @State private var custom=false
    private var status:String {
        guard engine.reminder.enabled else {return ""}
        if engine.deadline != nil {
            if engine.reminderSent {return "Sent for this timer"}
            if let due=engine.reminderDue {return "At "+due.formatted(date:.omitted,time:.standard)}
            return "Skipped · choose a shorter lead"
        }
        if engine.active {return "Timed sessions only"}
        return engine.reminder.banner ? "Activity and banner":"Activity only"
    }
    var body:some View {
        HStack(spacing:10) {
            Text("Reminder before timer ends")
            Spacer(minLength:4)
            Text(status).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            Menu(engine.reminder.label) {
                ForEach(ReminderSettings.presets,id:\.self) { n in
                    Button {
                        engine.reminder.leadSeconds=n
                    } label:{
                        if n==engine.reminder.leadSeconds {Label(ReminderSettings.name(n),systemImage:"checkmark")}
                        else {Text(ReminderSettings.name(n))}
                    }
                }
                Divider()
                Button("Custom…"){custom=true;showOptions=true}
            }.frame(width:engine.reminder.label.count>11 ? 162:110)
                .accessibilityLabel("Reminder before timer ends · "+engine.reminder.label)
            Button("Options…"){custom=false;showOptions=true}
                .accessibilityLabel("Reminder options")
        }.frame(height:25)
            .help("A timed session needs more time remaining than the selected lead. Shorter sessions skip the reminder.")
            .sheet(isPresented:$showOptions) {ReminderOptions(engine:engine,custom:custom)}
    }
}

private struct ReminderOptions:View {
    @ObservedObject var engine:Engine
    @Environment(\.dismiss) private var dismiss
    @State private var selection:Int
    @State private var hours:String
    @State private var minutes:String
    @State private var seconds:String
    @State private var banner:Bool

    init(engine:Engine,custom:Bool) {
        self.engine=engine
        let n=engine.reminder.leadSeconds
        let seed=n==0 ? 30:n
        _selection=State(initialValue:custom || !ReminderSettings.presets.contains(n) ? -1:n)
        _hours=State(initialValue:String(seed/3600))
        _minutes=State(initialValue:String(seed/60%60))
        _seconds=State(initialValue:String(seed%60))
        _banner=State(initialValue:engine.reminder.banner)
    }
    private var lead:Int? {
        selection == -1 ? ReminderSettings.custom(hours:hours,minutes:minutes,seconds:seconds):selection
    }
    private var message:String {
        guard let lead else {return "Enter 0–167 hours, 0–59 minutes and 0–59 seconds. Choose at least one second."}
        guard lead>0 else {return "Reminders are off. Timer expiry has a separate switch in Activity."}
        guard let deadline=engine.deadline else {
            return "For a one-minute session, try a 30-second reminder. “Until stopped” has no deadline."
        }
        if engine.reminderSent {return "This timer already sent a reminder. Extending it creates a new deadline."}
        let due=deadline.addingTimeInterval(-Double(lead))
        if due <= Date() {return "This timer has too little time left. Choose a shorter lead or extend the session."}
        return "Current timer · remind me at "+due.formatted(date:.omitted,time:.standard)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            Label("Keep Awake reminder",systemImage:"bell").font(.title2.bold())
            Text("Send one reminder to Activity before the timer ends. Sessions with less time left than the lead, or exactly that long, skip it.")
                .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Picker("Remind me",selection:$selection) {
                ForEach(ReminderSettings.presets,id:\.self){n in
                    Text(n==0 ? "Off":ReminderSettings.name(n)+" before").tag(n)
                }
                Text("Custom").tag(-1)
            }
            if selection == -1 {
                HStack(spacing:8) {
                    TextField("Hours",text:$hours).frame(width:56).accessibilityLabel("Hours")
                    Text("hr")
                    TextField("Minutes",text:$minutes).frame(width:56).accessibilityLabel("Minutes")
                    Text("min")
                    TextField("Seconds",text:$seconds).frame(width:56).accessibilityLabel("Seconds")
                    Text("sec")
                }.textFieldStyle(.roundedBorder)
            }
            if lead==nil {WarningLabel(message).font(.callout)}
            else {Text(message).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)}
            Divider()
            HStack {
                Toggle("Also show a banner",isOn:$banner).disabled(selection==0)
                Spacer()
                Button("Preview banner"){engine.onReminderPreview?()}
                    .disabled(!banner || (lead ?? 0)==0 || engine.onReminderPreview==nil)
            }
            HStack {
                Spacer()
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Button("Apply"){
                    guard let lead else {return}
                    engine.reminder=ReminderSettings(leadSeconds:lead,banner:banner)
                    dismiss()
                }.keyboardShortcut(.defaultAction).disabled(lead==nil)
            }
        }.padding(22).frame(width:433)
    }
}
