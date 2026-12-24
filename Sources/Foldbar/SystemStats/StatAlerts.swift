import Foundation
import SwiftUI

enum StatTrigger:String, Codable, CaseIterable {
    case off = "Off", warning = "Warning", critical = "Critical"
    func reached(_ band:Band) -> Bool {
        switch self {
        case .off: false
        case .warning: band != .normal
        case .critical: band == .critical
        }
    }
}

struct StatAlertRule:Codable, Equatable {
    var trigger = StatTrigger.off
    var duration = 60
    var cooldown = 300
    static let durations = [10,30,60,120,300,600,900]
    static let cooldowns = [0,60,300,900,1800,3600]
    var valid:Bool {Self.durations.contains(duration) && Self.cooldowns.contains(cooldown)}
    // A low battery on external power neither starts nor ends an incident. Charging
    // back above the limit still counts as a recovery.
    func observed(_ m:Metric,_ band:Band?,onBattery:Bool)->Band? {
        guard m == .battery,!onBattery,let band,trigger.reached(band) else {return band}
        return nil
    }
    static func interval(_ seconds:Int)->String {
        if seconds == 0 {return "None"}
        return seconds<60 ? "\(seconds) sec" : "\(seconds/60) min"
    }
}

struct StatAlertSettings:Codable,Equatable {
    static let key="statAlertsV1"
    private var rules=[String:StatAlertRule]()
    subscript(_ metric:Metric)->StatAlertRule {
        get {rules[metric.rawValue] ?? StatAlertRule()}
        set {rules[metric.rawValue]=newValue}
    }
    var valid:Bool {rules.allSatisfy {Metric(rawValue:$0.key) != nil && $0.value.valid}}
    var enabledCount:Int {rules.values.filter{$0.trigger != .off}.count}
    static func restore(_ defaults:UserDefaults = .standard)->Self {
        guard let data=defaults.data(forKey:key) else {return Self()}
        // List every rule so a missing field inside one is filled as well.
        var base=Self()
        for m in Metric.allCases {base[m]=StatAlertRule()}
        let saved=SavedData.recover(data,filling:base,valid:\.valid)
        if saved?.lost != false {SavedData.setAside(data,key:key,in:defaults)}
        return saved?.value ?? Self()
    }
}

// Alerts use the same input and limits as the color editor. A fixed or neutral
// appearance still has stored numeric limits. Never infer severity from a tint.
extension StatRule {
    var alertRule:Self {
        var copy=self
        if !mode.bands {copy.mode = .current}
        return copy
    }
    // The live number and its short average are the same reading, so switching between
    // them continues an incident. Other changes to the input or limits start over.
    func sameAlert(as other:Self)->Bool {
        func input(_ rule:Self)->ColorRule {rule.alertRule.mode == .average ? .current:rule.alertRule.mode}
        return input(self)==input(other) && warning==other.warning && critical==other.critical
    }
    func alertLimits(_ m:Metric)->String {
        if mode == .pressure || m == .pressure {return "macOS pressure"}
        if m == .heat {
            let names=["Nominal","Fair","Serious","Critical"]
            return names[Int(warning)]+" / "+names[Int(critical)]
        }
        let sign=m.lowIsWorse ? "≤ " : "≥ "
        let suffix=mode == .average ? "% avg" : m.unit
        return sign+String(format:"%.6g / %.6g ",warning,critical)+suffix
    }
}

// Sustained intervals use system uptime, which stops during sleep. Cooldowns use
// elapsed time, which includes sleep and ignores changes to the clock.
struct StatAlertTimeline {
    static var elapsed:TimeInterval {Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW))/1_000_000_000}
    private struct State {
        var since:TimeInterval?
        var previous:TimeInterval?
        var sent:TimeInterval?
        var latched=false
    }
    private var states=[Metric:State]()
    mutating func clear(_ m:Metric) {states[m]=nil}
    // Missing samples, interrupted polling and sleep break a pending interval.
    // They cannot rearm a delivered alert. Only an observed recovery can do so.
    mutating func interrupt() {
        for key in states.keys {
            states[key]?.since=nil
            states[key]?.previous=nil
        }
    }
    mutating func observePaused(_ m:Metric,rule:StatAlertRule,band:Band?)->Bool {
        guard let band,!rule.trigger.reached(band),states[m]?.latched == true else {return false}
        states[m]?.latched=false
        return true
    }
    func guards(now:Date=Date(),elapsed:TimeInterval=Self.elapsed)->[Metric:SnoozeSession.Guard] {
        states.compactMapValues {state in
            let sent=state.sent.map{now.addingTimeInterval($0-elapsed)}
            guard state.latched || (sent.map{now.timeIntervalSince($0)<3600} ?? false) else {return nil}
            return SnoozeSession.Guard(latched:state.latched,lastSent:sent)
        }
    }
    mutating func restoreGuards(_ snapshot:[Metric:SnoozeSession.Guard],now:Date=Date(),elapsed:TimeInterval=Self.elapsed) {
        states=snapshot.mapValues {value in
            let sent=value.lastSent.map{elapsed-max(0,now.timeIntervalSince($0))}
            return State(sent:sent,latched:value.latched)
        }
    }
    mutating func update(_ m:Metric,rule:StatAlertRule,band:Band?,now:TimeInterval,elapsed:TimeInterval,maxGap:TimeInterval)->Bool {
        guard rule.trigger != .off else {clear(m);return false}
        var state=states[m] ?? State()
        defer {states[m]=state}
        guard let band else {state.since=nil;state.previous=nil;return false}
        if let previous=state.previous {
            if now<=previous {return false}
            if now-previous>maxGap {state.since=nil}
        }
        state.previous=now
        guard rule.trigger.reached(band) else {
            state.since=nil
            state.latched=false
            return false
        }
        guard !state.latched else {return false}
        guard let since=state.since else {state.since=now;return false}
        guard now-since>=Double(rule.duration) else {return false}
        if let sent=state.sent,elapsed-sent<Double(rule.cooldown) {return false}
        state.sent=elapsed
        state.latched=true
        return true
    }
}

struct StatAlertEditor:View {
    let meter:Monitor
    @Environment(\.dismiss) private var dismiss
    @State private var draft:StatAlertSettings
    init(meter:Monitor) {
        self.meter=meter
        _draft=State(initialValue:meter.alerts)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Stat alerts").font(.title2.bold())
                Text("\(draft.enabledCount) active").foregroundStyle(.secondary)
                Spacer()
                SnoozeControl(meter:meter)
                Button("Turn all off"){
                    for m in Metric.allCases {draft[m].trigger = .off}
                }.disabled(draft.enabledCount==0)
            }
            Text("Light the arrow and add an Activity entry when a reading stays at or beyond a limit.")
            HStack(spacing:9) {
                Text("Reading").frame(width:153,alignment:.leading)
                Text("Warning / Critical").frame(width:160,alignment:.leading)
                Text("Trigger").frame(width:108)
                Text("Sustained for").frame(width:96)
                Text("Cooldown").frame(width:96)
            }.padding(.horizontal,10).font(.callout.weight(.medium)).foregroundStyle(.secondary)
            VStack(spacing:1) {
                ForEach(Metric.allCases) {m in row(m)}
            }
            VStack(alignment:.leading,spacing:4) {
                Text("Use Colors… to edit limits. Fixed and monochrome readings use their saved thresholds.")
                Text("Alerts repeat only after recovery and cooldown. Enabled alerts keep sampling even if the bar is hidden.")
            }.font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Text("Local only · No notification permissions needed").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Button("Apply"){meter.alerts=draft;dismiss()}.keyboardShortcut(.defaultAction)
            }
        }.padding(20).frame(width:716)
    }
    private func row(_ m:Metric)->some View {
        let off=draft[m].trigger == .off
        let limits=meter.ink[m].alertRule.alertLimits(m)
        return HStack(spacing:9) {
            HStack(spacing:7) {
                Image(systemName:m.icon).frame(width:18).foregroundStyle(off ? Color.secondary : .accentColor)
                Text(m.rawValue).fontWeight(off ? .regular:.medium)
            }.frame(width:153,alignment:.leading)
            Text(limits).font(.callout).monospacedDigit().lineLimit(1).truncationMode(.tail)
                .frame(width:160,alignment:.leading).help(limits)
            Picker(m.rawValue+" trigger",selection:$draft[m].trigger) {
                ForEach(StatTrigger.allCases,id:\.self) {Text($0.rawValue).tag($0)}
            }.labelsHidden().frame(width:108)
            Picker(m.rawValue+" sustained for",selection:$draft[m].duration) {
                ForEach(StatAlertRule.durations,id:\.self) {Text(StatAlertRule.interval($0)).tag($0)}
            }.labelsHidden().frame(width:96).disabled(off)
            Picker(m.rawValue+" cooldown",selection:$draft[m].cooldown) {
                ForEach(StatAlertRule.cooldowns,id:\.self) {Text(StatAlertRule.interval($0)).tag($0)}
            }.labelsHidden().frame(width:96).disabled(off)
        }.padding(.horizontal,10).frame(height:31)
            .background(off ? Color.primary.opacity(0.034):Color.accentColor.opacity(0.10),in:RoundedRectangle(cornerRadius:7))
    }
}
