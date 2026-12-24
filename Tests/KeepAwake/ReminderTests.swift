import Foundation

// Keeps saved values in memory so the test leaves no preference file behind.
private final class MemoryDefaults:UserDefaults {
    private var values=[String:Any]()
    override func set(_ value:Any?,forKey key:String) {values[key]=value}
    override func data(forKey key:String)->Data? {values[key] as? Data}
}

@main enum ReminderTests {
    static func main() throws {
        var count=0
        func check(_ condition:Bool,_ label:String) {
            precondition(condition,label)
            count+=1
        }
        let start=Date(timeIntervalSince1970:1_700_000_000)
        func t(_ offset:Double)->Date {start.addingTimeInterval(offset)}
        let settings=ReminderSettings(leadSeconds:30)
        check(!ReminderSettings().enabled && ReminderSettings().label=="Off","off by default")
        check(ReminderSettings(leadSeconds:604799).valid,"largest possible lead")
        for n in [Int.min,-1,604800,Int.max] {
            check(!ReminderSettings(leadSeconds:n).valid,"invalid lead")
        }
        check(settings.label=="30 sec" && ReminderSettings.name(300)=="5 min","short labels")
        check(ReminderSettings.name(3723)=="1 hr 2 min 3 sec","mixed labels")
        check(ReminderSettings.custom(hours:"",minutes:"",seconds:" 1 ")==1,"blank fields")
        check(ReminderSettings.custom(hours:"167",minutes:"59",seconds:"59")==604799,"maximum")
        for (h,m,s) in [("168","",""),("","60",""),("","","60"),("0","0","0"),("","","-1"),("",".5",""),("","x",""),(String(Int.max),"","")] {
            check(ReminderSettings.custom(hours:h,minutes:m,seconds:s)==nil,"malformed custom input")
        }
        for lead in ReminderSettings.presets+[1,59,3723,604799] {
            let config=ReminderSettings(leadSeconds:lead,banner:false)
            let encoded=try JSONEncoder().encode(config)
            let decoded=try JSONDecoder().decode(ReminderSettings.self,from:encoded)
            check(decoded==config,"codable")
            for length in [60,120,1800,3600,10080*60] {
                let end=t(Double(length))
                var schedule=ReminderSchedule()
                schedule.configure(deadline:end,settings:config,now:start)
                if lead==0 || lead>=length {
                    check(schedule.due==nil && schedule.take(at:start)==nil,"skip short or disabled")
                    check(schedule.take(at:end.addingTimeInterval(-1))==nil,"still suppressed near expiration")
                } else {
                    let due=end.addingTimeInterval(-Double(lead))
                    check(schedule.due==due,"correct due date")
                    check(schedule.take(at:due.addingTimeInterval(-0.01))==nil,"too early")
                    check(schedule.take(at:due)=="Keep Awake ends in "+config.label,"on time")
                    check(schedule.delivered && schedule.due==nil && schedule.take(at:due)==nil,"only once")
                    schedule.configure(deadline:end,settings:ReminderSettings(),now:due)
                    schedule.configure(deadline:end,settings:ReminderSettings(leadSeconds:1),now:due)
                    check(schedule.take(at:end.addingTimeInterval(-0.5))==nil,"settings cannot duplicate a delivery")
                }
            }
        }
        var schedule=ReminderSchedule()
        schedule.configure(deadline:t(60),settings:settings,now:start)
        schedule.configure(deadline:t(960),settings:settings,now:t(15))
        check(schedule.take(at:t(30))==nil && schedule.due==t(930),"extend before due")
        check(schedule.take(at:t(937.4))=="Keep Awake ends in 23 sec","wake inside reminder window")
        schedule.configure(deadline:t(1860),settings:settings,now:t(939))
        check(schedule.due==t(1830) && !schedule.delivered,"extend after reminder")
        check(schedule.take(at:t(1860))==nil && schedule.due==nil,"wake at expiration")
        schedule.configure(deadline:t(2460),settings:settings,now:t(1900))
        check(schedule.take(at:t(2600))==nil,"wake after expiration")
        schedule.configure(deadline:t(2800),settings:settings,now:t(2710))
        schedule.configure(deadline:nil,settings:settings,now:t(2750))
        check(schedule.take(at:t(2770))==nil && schedule.due==nil,"stop or indefinite")
        schedule.configure(deadline:t(2800),settings:settings,now:t(2710))
        schedule.configure(deadline:t(2900),settings:settings,now:t(2740))
        check(schedule.take(at:t(2770))==nil && schedule.due==t(2870),"replace timer")
        schedule.configure(deadline:t(2900),settings:ReminderSettings(leadSeconds:120),now:t(2790))
        check(schedule.due==nil,"late configuration")
        schedule.configure(deadline:t(2900),settings:ReminderSettings(leadSeconds:5),now:t(2791))
        check(schedule.due==t(2895),"shorter lead during active session")
        schedule.configure(deadline:t(2900),settings:ReminderSettings(leadSeconds:5,banner:false),now:t(2895))
        check(schedule.take(at:t(2895)) != nil,"banner-only changes preserve delivery")
        schedule.configure(deadline:t(3100),settings:settings,now:t(2900))
        schedule.configure(deadline:t(3100),settings:ReminderSettings(),now:t(2950))
        check(schedule.take(at:t(3070))==nil && schedule.due==nil,"disabling suppresses upcoming reminder")
        let saved=MemoryDefaults()
        let copy=ReminderSettings.key+".unreadable"
        check(ReminderSettings.restore(saved)==ReminderSettings() && saved.data(forKey:copy)==nil,"nothing saved")
        saved.set(Data(#"{"leadSeconds":120}"#.utf8),forKey:ReminderSettings.key)
        check(ReminderSettings.restore(saved)==ReminderSettings(leadSeconds:120,banner:true),"missing banner uses the default")
        saved.set(Data(#"{"banner":false}"#.utf8),forKey:ReminderSettings.key)
        check(ReminderSettings.restore(saved)==ReminderSettings(leadSeconds:0,banner:false),"missing lead uses the default")
        check(saved.data(forKey:copy)==nil,"readable settings need no copy")
        for (text,expected) in [(#"{"leadSeconds":-5,"banner":false}"#,ReminderSettings(leadSeconds:0,banner:false)),("not settings",ReminderSettings())] {
            saved.set(Data(text.utf8),forKey:ReminderSettings.key)
            check(ReminderSettings.restore(saved)==expected,"only unreadable settings use defaults")
            check(saved.data(forKey:copy)==Data(text.utf8),"unreadable settings are kept")
        }
        // Backup import decodes this type directly and must still reject a partial file.
        check((try? JSONDecoder().decode(ReminderSettings.self,from:Data(#"{"leadSeconds":120}"#.utf8)))==nil,"strict decoding")
        var timeout=BannerTimeout(15)
        check(timeout.start(at:t(0))==15,"full banner time")
        timeout.pause(at:t(5))
        timeout.pause(at:t(9))
        check(timeout.remaining==10 && timeout.start(at:t(60))==10,"time under the pointer doesn’t count")
        timeout.pause(at:t(69.5))
        check(timeout.start(at:t(80))==BannerTimeout.grace,"short grace after the pointer leaves")
        print("Passed \(count) reminder checks for timing, custom leads, once-only delivery, wake, cancellation, extension, saved settings and banner time")
    }
}
