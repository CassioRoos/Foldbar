import Foundation
import SwiftUI

enum SnoozePreset:String,Codable,CaseIterable {
    case quarterHour, hour, tomorrow, custom
}

struct SnoozeSettings:Codable,Equatable {
    static let key="statSnoozeV1"
    var preferred:SnoozePreset = .hour
    var customMinutes=45
    var morningHour=8
    var morningMinute=0
    var valid:Bool {
        (1...10080).contains(customMinutes) && (0..<24).contains(morningHour) && (0..<60).contains(morningMinute)
    }
    static func restore(_ defaults:UserDefaults = .standard)->Self {
        guard let data=defaults.data(forKey:key) else {return Self()}
        let saved=SavedData.recover(data,filling:Self(),valid:\.valid)
        if saved?.lost != false {SavedData.setAside(data,key:key,in:defaults)}
        return saved?.value ?? Self()
    }
    func end(_ preset:SnoozePreset,from now:Date=Date(),calendar:Calendar = .current)->Date? {
        guard valid else {return nil}
        switch preset {
        case .quarterHour:return now.addingTimeInterval(900)
        case .hour:return now.addingTimeInterval(3600)
        case .custom:return now.addingTimeInterval(Double(customMinutes)*60)
        case .tomorrow:
            guard let day=calendar.date(byAdding:.day,value:1,to:calendar.startOfDay(for:now)) else {return nil}
            // A skipped clock time advances to the next valid minute. During a
            // repeated hour choose the first occurrence on that calendar day.
            return calendar.date(bySettingHour:morningHour,minute:morningMinute,second:0,of:day,
                                 matchingPolicy:.nextTime,repeatedTimePolicy:.first,direction:.forward)
        }
    }
    // Use a stable day for the time-only editor, independent of today's DST.
    var clockTime:Date {
        get {
            var calendar=Calendar(identifier:.gregorian)
            calendar.timeZone = .current
            return calendar.date(from:DateComponents(year:2001,month:1,day:15,hour:morningHour,minute:morningMinute)) ?? Date()
        }
        set {
            morningHour=Calendar.current.component(.hour,from:newValue)
            morningMinute=Calendar.current.component(.minute,from:newValue)
        }
    }
    func label(_ preset:SnoozePreset)->String {
        switch preset {
        case .quarterHour:"15 minutes"
        case .hour:"1 hour"
        case .tomorrow:"Until tomorrow at "+clockTime.formatted(date:.omitted,time:.shortened)
        case .custom:"Custom · \(customMinutes) min"
        }
    }
    static func summary(_ date:Date)->String {
        "Until "+date.formatted(date:Calendar.current.isDateInToday(date) ? .omitted:.abbreviated,time:.shortened)
    }
}

// This temporary record never enters a settings backup. The guard state
// prevents a relaunch while paused from rearming an already reported episode.
struct SnoozeSession:Codable {
    struct Guard:Codable,Equatable {
        var latched:Bool
        var lastSent:Date?
    }
    static let key="statSnoozeUntilV1"
    let until:Date
    var guards:[Metric:Guard]
    func store(_ defaults:UserDefaults = .standard) {
        if let data=try? JSONEncoder().encode(self) {defaults.set(data,forKey:Self.key)}
    }
    static func restore(_ defaults:UserDefaults = .standard,now:Date=Date())->Self? {
        guard let data=defaults.data(forKey:key) else {return nil}
        // Without a readable end time the pause is over. Its guards still apply.
        let saved=SavedData.recover(data,filling:Self(until:now,guards:[:])){$0.until.timeIntervalSince(now)<=8*86400}
        if saved?.lost != false {SavedData.setAside(data,key:key,in:defaults)}
        return saved?.value
    }
}

struct SnoozeControl:View {
    @ObservedObject var meter:Monitor
    @State private var editing=false
    var body:some View {
        Menu {
            if meter.isSnoozed {
                Text(meter.snoozeSummary)
                Button("Resume stat alerts"){meter.resumeAlerts()}
                Divider()
            }
            Button((meter.isSnoozed ? "Restart · ":"Snooze · ")+meter.snooze.label(meter.snooze.preferred)) {
                meter.snoozeAlerts(meter.snooze.preferred)
            }
            Divider()
            ForEach(SnoozePreset.allCases.filter{$0 != meter.snooze.preferred},id:\.self) { preset in
                Button(meter.snooze.label(preset)){meter.snoozeAlerts(preset)}
            }
            Divider()
            Button("Snooze settings…"){editing=true}
        } label: {
            Label(meter.isSnoozed ? "Paused":"Snooze",systemImage:meter.isSnoozed ? "bell.slash.fill":"bell")
        }.frame(width:123)
            .help(meter.isSnoozed ? "Stat alerts paused · "+meter.snoozeSummary : "Pause stat alerts or edit snooze settings")
            .sheet(isPresented:$editing){SnoozeEditor(meter:meter)}
    }
}

struct SnoozeEditor:View {
    @ObservedObject var meter:Monitor
    @Environment(\.dismiss) private var dismiss
    @State private var draft:SnoozeSettings
    @State private var minutes:String
    init(meter:Monitor) {
        self.meter=meter
        _draft=State(initialValue:meter.snooze)
        _minutes=State(initialValue:String(meter.snooze.customMinutes))
    }
    private var valid:Bool {
        guard let n=Int(minutes.trimmingCharacters(in:.whitespacesAndNewlines)) else {return false}
        return (1...10080).contains(n)
    }
    private func save(andStart:Bool) {
        guard valid else {return}
        meter.snooze=draft
        if andStart {meter.snoozeAlerts(draft.preferred)}
        dismiss()
    }
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text("Snooze stat alerts").font(.title2.bold())
                Spacer()
                Image(systemName:"bell.slash").font(.title2).foregroundStyle(Color.accentColor)
            }
            Text("Pause new stat alerts without changing your rules. Terminal jobs, Shortcuts and Keep Awake events still arrive.")
                .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if meter.isSnoozed {
                HStack {
                    Text(meter.snoozeSummary).fontWeight(.medium)
                    Spacer()
                    Button("Resume now"){meter.resumeAlerts()}
                }.padding(11).background(Color.accentColor.opacity(0.10),in:RoundedRectangle(cornerRadius:10))
            }
            VStack(alignment:.leading,spacing:13) {
                HStack {
                    Text("Default snooze")
                    Spacer()
                    Picker("Default snooze",selection:$draft.preferred) {
                        ForEach(SnoozePreset.allCases,id:\.self) {p in Text(draft.label(p)).tag(p)}
                    }.labelsHidden().frame(width:222)
                }
                Divider()
                HStack {
                    Text("Custom duration")
                    Spacer()
                    TextField("Minutes",text:$minutes)
                        .multilineTextAlignment(.trailing).frame(width:78).accessibilityLabel("Custom snooze minutes")
                        .onChange(of:minutes){_,text in
                            if let n=Int(text.trimmingCharacters(in:.whitespacesAndNewlines)),(1...10080).contains(n) {
                                draft.customMinutes=n
                            }
                        }
                    Text("min")
                }
                if !valid {
                    WarningLabel("Enter a whole number from 1 to 10,080.").font(.callout)
                }
                HStack {
                    Text("Tomorrow at")
                    Spacer()
                    DatePicker("Local time tomorrow",selection:$draft.clockTime,displayedComponents:.hourAndMinute)
                        .labelsHidden().fixedSize()
                }
            }.padding(14).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:12))
            if let end=draft.end(draft.preferred),valid {
                Text("If started now · "+SnoozeSettings.summary(end)).font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Button("Reset"){draft=SnoozeSettings();minutes=String(draft.customMinutes)}
                Spacer()
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Button("Save"){save(andStart:false)}.disabled(!valid)
                Button(meter.isSnoozed ? "Save & restart" : "Save & snooze"){save(andStart:true)}
                    .disabled(!valid).keyboardShortcut(.defaultAction)
            }
        }.padding(21).frame(width:478)
    }
}
