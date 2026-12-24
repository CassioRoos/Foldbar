import Foundation

enum AwakeTime {
    static let presets = [1,5,10,15,30,60,120,300,-1]
    static func valid(_ minutes:Int) -> Bool {minutes == -1 || (1...10080).contains(minutes)}
    static func name(_ minutes:Int) -> String {
        if minutes == -1 {return "Until stopped"}
        if minutes == 1 {return "1 minute"}
        if minutes == 60 {return "1 hour"}
        if minutes % 60 == 0 {return "\(minutes/60) hours"}
        return "\(minutes) minutes"
    }
    static func remaining(_ seconds:Int) -> String {
        let n = max(0,seconds)
        if n >= 3600 {return String(format:"%d:%02d:%02d",n/3600,(n/60)%60,n%60)}
        return String(format:"%02d:%02d",n/60,n%60)
    }
    static func custom(_ string:String) -> Int? {
        guard let n = Int(string.trimmingCharacters(in:.whitespacesAndNewlines)),n>0,valid(n) else {return nil}
        return n
    }
}

struct ReminderSettings:Codable,Equatable {
    static let key="awakeReminder"
    static let presets=[0,30,60,120,300,600,900,1800,3600]
    // The largest timed session is seven days. A lead shorter than that stays useful.
    static let maximum=7*24*3600-1
    var leadSeconds=0
    var banner=true
    var valid:Bool {(0...Self.maximum).contains(leadSeconds)}
    var enabled:Bool {valid && leadSeconds>0}
    var label:String {Self.name(leadSeconds)}
    static func name(_ seconds:Int)->String {
        guard seconds>0 else {return "Off"}
        var parts=[String]()
        if seconds>=3600 {parts.append("\(seconds/3600) hr")}
        if seconds/60%60>0 {parts.append("\(seconds/60%60) min")}
        if seconds%60>0 {parts.append("\(seconds%60) sec")}
        return parts.joined(separator:" ")
    }
    static func custom(hours:String,minutes:String,seconds:String)->Int? {
        func parse(_ text:String,limit:Int)->Int? {
            let s=text.trimmingCharacters(in:.whitespacesAndNewlines)
            if s.isEmpty {return 0}
            guard s.allSatisfy({$0.isNumber}),let n=Int(s),(0...limit).contains(n) else {return nil}
            return n
        }
        guard let h=parse(hours,limit:167),let m=parse(minutes,limit:59),let s=parse(seconds,limit:59) else {return nil}
        let total=h*3600+m*60+s
        return total>0 ? total:nil
    }
    static func restore(_ defaults:UserDefaults = .standard)->Self {
        guard let data=defaults.data(forKey:key) else {return Self()}
        guard let value=SavedData.decode(data,filling:Self()),value.valid else {
            SavedData.setAside(data,key:key,in:defaults)
            return Self()
        }
        return value
    }
}

// Time spent under the pointer doesn’t count toward closing the banner.
struct BannerTimeout {
    static let grace=3.0
    private(set) var remaining:Double
    private var started:Date?
    init(_ seconds:Double) {remaining=seconds}
    mutating func start(at now:Date)->Double {
        started=now
        return remaining
    }
    mutating func pause(at now:Date) {
        guard let started else {return}
        remaining=max(Self.grace,remaining-now.timeIntervalSince(started))
        self.started=nil
    }
}

// Session state stays in memory. Only a new deadline can authorize another delivery.
struct ReminderSchedule {
    private(set) var deadline:Date?
    private(set) var due:Date?
    private(set) var delivered=false
    private var leadSeconds=0
    mutating func configure(deadline end:Date?,settings:ReminderSettings,now:Date) {
        guard end != deadline || settings.leadSeconds != leadSeconds else {return}
        if end != deadline {delivered=false}
        deadline=end
        leadSeconds=settings.leadSeconds
        due=nil
        guard !delivered,settings.enabled,let end else {return}
        let target=end.addingTimeInterval(-Double(leadSeconds))
        // Suppress retroactive reminders for short timers or a change made too late.
        if target>now {due=target}
    }
    mutating func take(at now:Date)->String? {
        guard let deadline,let due,now>=due else {return nil}
        self.due=nil
        let left=deadline.timeIntervalSince(now)
        guard left>0 else {return nil}
        delivered=true
        return "Keep Awake ends in "+ReminderSettings.name(Int(ceil(left)))
    }
}
