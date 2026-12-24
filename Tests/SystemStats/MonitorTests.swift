import AppKit
@main enum MonitorTests {
    private static func alertGuards() {
        let rule=StatAlertRule(trigger:.warning,duration:10,cooldown:3600)
        var timeline=StatAlertTimeline()
        func fired(_ m:Metric,_ now:Double,_ band:Band?,asleep:Double=0)->Bool {
            timeline.update(m,rule:rule,band:band,now:now,elapsed:now+asleep,maxGap:10)
        }
        // Two hours of sleep count toward the cooldown but never toward the interval.
        precondition(!fired(.cpu,0,.warning) && fired(.cpu,10,.warning) && !fired(.cpu,11,.normal))
        precondition(!fired(.cpu,12,.warning) && !fired(.cpu,22,.warning))
        timeline.interrupt()
        precondition(!fired(.cpu,23,.warning,asleep:7200) && !fired(.cpu,32,.warning,asleep:7200))
        precondition(fired(.cpu,33,.warning,asleep:7200))
        // A network gap keeps a delivered alert latched.
        let upload=StatRule(.current,10,50)
        func network(_ value:Double?)->Band? {upload.band(.up,upload.level(.up,value:value,average:nil,pressure:nil))}
        precondition(!fired(.up,0,network(20_000_000)) && fired(.up,10,network(20_000_000)))
        precondition(network(nil)==nil && !fired(.up,11,network(nil)))
        timeline.interrupt()
        for t in 12...40 {precondition(!fired(.up,Double(t),network(20_000_000),asleep:7200))}
        // A low battery waits for battery power, and plugging in does not rearm it.
        precondition(rule.observed(.battery,.critical,onBattery:false)==nil && rule.observed(.battery,.critical,onBattery:true) == .critical)
        precondition(rule.observed(.battery,.normal,onBattery:false) == .normal && rule.observed(.cpu,.critical,onBattery:false) == .critical)
        for t in 0...20 {precondition(!fired(.battery,Double(t),rule.observed(.battery,.critical,onBattery:false)))}
        precondition(!fired(.battery,21,.warning) && fired(.battery,31,.warning))
        precondition(!fired(.battery,32,rule.observed(.battery,.warning,onBattery:false)))
        for t in 33...60 {precondition(!fired(.battery,Double(t),.warning,asleep:7200))}
        let start=StatAlertTimeline.elapsed
        precondition(start>=ProcessInfo.processInfo.systemUptime-1)
        print("Passed cooldown across sleep, network gaps and battery alerts on external power")
    }
    @MainActor private static func savedSettings(_ d:UserDefaults) throws {
        func edit<T:Encodable>(_ value:T,_ change:(inout [String:Any])->Void) throws->Data {
            var object=try JSONSerialization.jsonObject(with:JSONEncoder().encode(value)) as! [String:Any]
            change(&object)
            return try JSONSerialization.data(withJSONObject:object)
        }
        func aside(_ key:String)->Data? {d.data(forKey:key+".unreadable")}
        let keys=[BarOptions.key,InkSettings.key,StatAlertSettings.key,SnoozeSettings.key,SnoozeSession.key]
        func reset() {for key in keys {d.removeObject(forKey:key);d.removeObject(forKey:key+".unreadable")}}
        reset()
        d.removeObject(forKey:"barInk")
        defer {reset()}
        var bar=BarOptions()
        bar.pins=[.gpu,.disk]
        bar.interval=10
        d.set(try edit(bar){$0["bits"]=nil;$0["future"]=1},forKey:BarOptions.key)
        var ink=InkSettings()
        ink[.cpu].warning=41
        ink.part = .graph
        d.set(try edit(ink){
            var rules=$0["rules"] as! [String:Any],cpu=rules["CPU"] as! [String:Any]
            cpu["violetPeak"]=nil
            rules["CPU"]=cpu
            $0["rules"]=rules
            $0["contrast"]=nil
        },forKey:InkSettings.key)
        var alerts=StatAlertSettings()
        alerts[.disk]=StatAlertRule(trigger:.critical,duration:120,cooldown:900)
        d.set(try edit(alerts){
            var rules=$0["rules"] as! [String:Any],disk=rules["Storage free"] as! [String:Any]
            disk["cooldown"]=nil
            rules["Storage free"]=disk
            $0["rules"]=rules
        },forKey:StatAlertSettings.key)
        var snooze=SnoozeSettings()
        snooze.customMinutes=77
        d.set(try edit(snooze){$0["morningMinute"]=nil},forKey:SnoozeSettings.key)
        let until=Date().addingTimeInterval(600)
        d.set(try edit(SnoozeSession(until:until,guards:[:])){$0["guards"]=nil},forKey:SnoozeSession.key)
        precondition(BarOptions.restore(d)==bar && SnoozeSettings.restore(d)==snooze)
        let colors=InkSettings.restore(d)
        precondition(colors.part == .graph && colors.contrast == .auto && colors[.cpu]==ink[.cpu] && colors.valid)
        precondition(StatAlertSettings.restore(d)[.disk]==StatAlertRule(trigger:.critical,duration:120,cooldown:300))
        precondition(SnoozeSession.restore(d).map{abs($0.until.timeIntervalSince(until))<0.001 && $0.guards.isEmpty} == true)
        precondition(keys.allSatisfy{aside($0)==nil})
        // Guards written by 2.9 as wall times still load.
        d.set(Data(#"{"until":800000000,"guards":["CPU",{"latched":true,"lastSent":799990000}]}"#.utf8),forKey:SnoozeSession.key)
        let old=SnoozeSession.restore(d,now:Date(timeIntervalSinceReferenceDate:799_999_000))
        precondition(old?.guards[.cpu]==SnoozeSession.Guard(latched:true,lastSent:Date(timeIntervalSinceReferenceDate:799_990_000)))
        let broken=Data("damaged".utf8)
        for key in keys {d.set(broken,forKey:key)}
        precondition(BarOptions.restore(d)==BarOptions() && InkSettings.restore(d)==InkSettings() && StatAlertSettings.restore(d)==StatAlertSettings())
        precondition(SnoozeSettings.restore(d)==SnoozeSettings() && SnoozeSession.restore(d)==nil)
        precondition(keys.allSatisfy{aside($0)==broken && d.data(forKey:$0)==broken})
        // A reading from another version is dropped without losing the known rules.
        d.set(try edit(alerts){
            var rules=$0["rules"] as! [String:Any]
            rules["Fan speed"]=rules["Storage free"]
            $0["rules"]=rules
        },forKey:StatAlertSettings.key)
        let known=StatAlertSettings.restore(d)
        precondition(Metric.allCases.allSatisfy{known[$0]==alerts[$0]} && aside(StatAlertSettings.key) != broken)
        // One unknown value leaves the rest of its group alone.
        reset()
        func change(_ group:Any?,_ name:String,_ field:String,_ value:Any)->[String:Any] {
            var rules=group as! [String:Any],rule=rules[name] as! [String:Any]
            rule[field]=value
            rules[name]=rule
            return rules
        }
        alerts[.cpu]=StatAlertRule(trigger:.warning,duration:60,cooldown:900)
        d.set(try edit(alerts){$0["rules"]=change($0["rules"],"CPU","duration",1800)},forKey:StatAlertSettings.key)
        var rules=StatAlertSettings.restore(d)
        precondition(rules[.disk]==alerts[.disk] && rules[.cpu]==alerts[.cpu] && aside(StatAlertSettings.key) != nil)
        d.set(try edit(alerts){$0["rules"]=change($0["rules"],"CPU","trigger","Emergency")},forKey:StatAlertSettings.key)
        rules=StatAlertSettings.restore(d)
        precondition(rules[.disk]==alerts[.disk] && rules[.cpu]==StatAlertRule(trigger:.off,duration:60,cooldown:900))
        bar.enabled=false
        d.set(try edit(bar){$0["pins"]=["GPU","Fan speed","Storage free"];$0["interval"]=60},forKey:BarOptions.key)
        var expected=bar
        expected.interval=2
        precondition(BarOptions.restore(d)==expected && aside(BarOptions.key) != nil)
        ink[.cpu].warning=95
        ink[.cpu].critical=98
        d.set(try edit(ink){$0["rules"]=change($0["rules"],"CPU","mode","Rainbow")},forKey:InkSettings.key)
        let kept=InkSettings.restore(d)
        precondition(kept[.cpu]==ink[.cpu] && kept.part == .graph && aside(InkSettings.key) != nil)
        d.set(try edit(snooze){$0["preferred"]="weekend"},forKey:SnoozeSettings.key)
        precondition(SnoozeSettings.restore(d)==snooze)
        print("Passed filled, damaged and unknown saved stat settings")
    }
    @MainActor private static func layoutUndo(_ d:UserDefaults) throws {
        let meter=Monitor(defaults:d)
        let original=meter.options
        defer {d.removeObject(forKey:BarOptions.key)}
        var edited=original
        edited.pins=[.disk]
        edited.bits=true
        meter.options=edited
        precondition(meter.undoOptions==nil)
        meter.replaceOptions(BarOptions())
        precondition(meter.options==BarOptions() && meter.undoOptions==edited)
        meter.undoReplacement()
        precondition(meter.options==edited && meter.undoOptions==nil && BarOptions.restore(d)==edited)
        meter.replaceOptions(BarOptions())
        meter.options.interval=10
        precondition(meter.undoOptions==nil)
        meter.replaceOptions(meter.options)
        precondition(meter.undoOptions==nil && meter.trend(.cpu)=="No history yet")
        print("Passed undo for presets and reset")
    }
    // The saved guards show whether an edit forgot a delivered alert.
    @MainActor private static func ruleEdits(_ d:UserDefaults) throws {
        defer {for key in [StatAlertSettings.key,SnoozeSession.key,InkSettings.key] {d.removeObject(forKey:key)}}
        var rules=StatAlertSettings()
        rules[.cpu]=StatAlertRule(trigger:.warning,duration:60,cooldown:300)
        d.set(try JSONEncoder().encode(rules),forKey:StatAlertSettings.key)
        SnoozeSession(until:Date().addingTimeInterval(600),guards:[.cpu:.init(latched:true,lastSent:Date())]).store(d)
        let meter=Monitor(defaults:d)
        meter.alerts[.cpu].cooldown=0
        meter.alerts[.cpu].duration=10
        precondition(SnoozeSession.restore(d)?.guards[.cpu]?.latched == true)
        for mode in [ColorRule.mono,.average,.fixed,.current] {
            meter.ink[.cpu].mode=mode
            precondition(SnoozeSession.restore(d)?.guards[.cpu]?.latched == true)
        }
        meter.alerts[.cpu].trigger = .critical
        precondition(SnoozeSession.restore(d)?.guards.isEmpty == true)
        meter.resumeAlerts()
        print("Passed cooldown and duration edits after a delivered alert")
    }
    @MainActor static func main() async throws {
        var colors=InkSettings()
        for m in Metric.allCases {
            var rule=colors[m]
            precondition(rule.valid(m))
            if [.up,.down,.uptime].contains(m) {precondition(rule.mode == .mono)}
            for mode in m.modes {
                rule.mode=mode
                precondition(rule.valid(m))
                precondition(rule.tint(m,nil,light:true)==nil)
                if mode.bands {
                    let a=mode == .pressure ? 1:rule.warning, b=mode == .pressure ? 2:rule.critical
                    precondition(rule.band(m,a) == .warning && rule.band(m,b) == .critical)
                    precondition(rule.band(m,m.lowIsWorse ? a+1 : 0) == .normal)
                    for light in [true,false] {
                        precondition(rule.tint(m,a,light:light) != rule.tint(m,b,light:light))
                    }
                } else {
                    precondition((rule.tint(m,30,light:true) == nil) == (mode == .mono))
                }
            }
            rule.mode = .current
            rule.colors[1]=RGB(0x66ccff)
            precondition(rule.tint(m,rule.warning,light:true) == RGB(0x66ccff))
            colors[m]=rule
            rule.critical=rule.warning
            precondition(!rule.valid(m))
        }
        precondition(colors[.up].level(.up,value:12_500_000,average:nil,pressure:nil)==12.5)
        precondition(colors[.uptime].level(.uptime,value:5400,average:nil,pressure:nil)==1.5)
        let preset=InkSettings()
        precondition(preset.tint(.cpu,value:99,average:60,pressure:0,light:true)==StatRule.traffic[0])
        precondition(preset.tint(.ram,value:98,average:90,pressure:0,light:true)==StatRule.traffic[0])
        precondition(preset.tint(.ram,value:98,average:90,pressure:nil,light:true)==nil)
        precondition(preset.tint(.ram,value:35,average:0,pressure:2,light:true)==StatRule.traffic[2])
        colors[.cpu].violetPeak=true
        precondition(colors.tint(.cpu,value:100,average:0,pressure:nil,light:true)==RGB(0xDB9BFF))
        precondition(RGB(RGB(0x60CDEF).color)==RGB(0x60CDEF))
        precondition(RGB(0).foreground(light:true) != RGB(0))
        precondition(RGB(0xffffff).foreground(light:false) != RGB(0xffffff))
        // A suite named by path lives in this folder. The preferences daemon would write an
        // empty file back to ~/Library/Preferences seconds after a named suite was removed.
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("FoldbarTest."+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let suite=folder.appendingPathComponent("Settings").path
        let d=UserDefaults(suiteName:suite)!
        defer {
            d.removePersistentDomain(forName:suite)
            try? FileManager.default.removeItem(at:folder)
        }
        let old=#"{"ramPeak":"Soft red","cpuPeak":"Red to violet","hot":83,"ram":"Percentage","contrast":"Dark text","warm":55,"part":"Graphs","cpu":"Monochrome"}"#
        d.set(Data(old.utf8),forKey:"barInk")
        let upgraded=InkSettings.restore(d)
        precondition(upgraded.part == .graph && upgraded.contrast == .dark && upgraded[.cpu].mode == .mono)
        precondition(upgraded[.ram].critical==83 && upgraded[.ram].mode == .current)
        d.set(try JSONEncoder().encode(colors),forKey:InkSettings.key)
        precondition(InkSettings.restore(d)==colors)
        colors[.ram].critical=125
        d.set(try JSONEncoder().encode(colors),forKey:InkSettings.key)
        // Only the impossible limit goes back to its default.
        let repaired=InkSettings.restore(d)
        colors[.ram].critical=Metric.ram.standard.critical
        precondition(repaired==colors)
        print("Passed all 12 color rules, thresholds, scale directions, units, missing values, native colors, migration and persistence")
        // The right edge remains fixed when changing layouts. Test both edges
        // of a notch, negative-origin screens, and restoration on a roomy display.
        let screen=CGRect(x:0,y:0,width:1512,height:982)
        let right=CGRect(x:850,y:950,width:662,height:32)
        func fit(_ x:CGFloat,shift:CGFloat=0,notch:Bool=true,current:CGFloat=15)->BarFit {
            let frame=CGRect(x:x-current-10+shift,y:950,width:current+10,height:32)
            let available=BarFit.budget(frame:frame,screen:screen.offsetBy(dx:shift,dy:0),
                                        rightArea:notch ? right.offsetBy(dx:shift,dy:0):nil,currentWidth:current)!
            return BarFit.pick(available:available,full:304,compact:114)
        }
        precondition(fit(1180) == .full && fit(1150) == .compact && fit(950) == .arrow)
        precondition(fit(1170,shift:-1512,current:114) == .full)
        precondition(fit(1169,current:304) == .compact)
        precondition(fit(850) == .arrow && fit(850,notch:false) == .full)
        precondition(BarFit.budget(frame:.zero,screen:screen,rightArea:right,currentWidth:0)==nil)
        precondition(BarFit.pick(available:114,full:304,compact:114) == .compact)
        var rules=StatAlertSettings()
        precondition(rules.valid && rules.enabledCount==0)
        let warning=StatAlertRule(trigger:.warning,duration:10,cooldown:60)
        let critical=StatAlertRule(trigger:.critical,duration:10,cooldown:0)
        var timeline=StatAlertTimeline()
        func fired(_ time:TimeInterval,_ band:Band?,_ m:Metric = .cpu,_ rule:StatAlertRule?=nil)->Bool {
            timeline.update(m,rule:rule ?? rules[m],band:band,now:time,elapsed:time,maxGap:10)
        }
        for m in Metric.allCases {
            precondition(!fired(0,.critical,m))
            rules[m]=warning
            precondition(!fired(1,.warning,m) && !fired(10,.warning,m))
            precondition(fired(11,.critical,m))
            precondition(!fired(12,.critical,m) && !fired(100,.critical,m))
            precondition(!fired(101,nil,m) && !fired(102,.critical,m) && !fired(112,.critical,m))
            precondition(!fired(113,.normal,m) && !fired(114,.warning,m) && fired(124,.warning,m))
            precondition(!fired(125,.normal,m) && !fired(126,.critical,m) && !fired(136,.critical,m))
            for t in 137...183 {precondition(!fired(Double(t),.critical,m))}
            precondition(fired(184,.critical,m))
            timeline.clear(m)
            rules[m]=critical
            precondition(!fired(0,.critical,m) && !fired(10,.warning,m) && !fired(20,.critical,m))
            precondition(!fired(21,nil,m) && !fired(30,.critical,m))
            precondition(!fired(30,.critical,m) && !fired(41,.critical,m))
            timeline.interrupt()
            precondition(!fired(50,.critical,m) && fired(60,.critical,m))
            precondition(!fired(61,.normal,m) && !fired(62,.critical,m) && fired(72,.critical,m))
            precondition(!fired(73,.critical,m,StatAlertRule()))
        }
        let neutral=preset[.up].alertRule
        precondition(neutral.band(.up,neutral.level(.up,value:10_000_000,average:nil,pressure:nil)) == .warning)
        precondition(preset[.ram].alertRule.band(.ram,2) == .critical)
        precondition(rules.enabledCount==12)
        d.set(try JSONEncoder().encode(rules),forKey:StatAlertSettings.key)
        precondition(StatAlertSettings.restore(d)==rules)
        rules[.swap].duration = -1
        precondition(!rules.valid)
        d.set(try JSONEncoder().encode(rules),forKey:StatAlertSettings.key)
        // Only the bad duration goes back to its default. No alert turns off.
        rules[.swap].duration=StatAlertRule().duration
        precondition(StatAlertSettings.restore(d)==rules)
        print("Passed display fit, all 12 sustained triggers, sleep, gaps, cooldown, recovery, validation and persistence")
        alertGuards()
        try savedSettings(d)
        let snoozeDefaults=SnoozeSettings()
        precondition(snoozeDefaults.valid && snoozeDefaults.preferred == .hour)
        var eastern=Calendar(identifier:.gregorian)
        eastern.timeZone=TimeZone(identifier:"America/New_York")!
        let spring=eastern.date(from:DateComponents(year:2026,month:3,day:7,hour:8))!
        let autumn=eastern.date(from:DateComponents(year:2026,month:10,day:31,hour:8))!
        precondition(snoozeDefaults.end(.quarterHour,from:spring)?.timeIntervalSince(spring)==900)
        precondition(snoozeDefaults.end(.hour,from:spring)?.timeIntervalSince(spring)==3600)
        precondition(snoozeDefaults.end(.custom,from:spring)?.timeIntervalSince(spring)==2700)
        precondition(snoozeDefaults.end(.tomorrow,from:spring,calendar:eastern)?.timeIntervalSince(spring)==23*3600)
        precondition(snoozeDefaults.end(.tomorrow,from:autumn,calendar:eastern)?.timeIntervalSince(autumn)==25*3600)
        var custom=snoozeDefaults
        custom.morningHour=2
        custom.morningMinute=30
        let skipped=custom.end(.tomorrow,from:spring,calendar:eastern)!
        precondition(eastern.component(.hour,from:skipped)==3 && eastern.component(.minute,from:skipped)==0)
        custom.morningHour=1
        let repeated=custom.end(.tomorrow,from:autumn,calendar:eastern)!
        precondition(repeated.timeIntervalSince(autumn)==17.5*3600)
        custom.morningHour=0
        custom.morningMinute=0
        let midnight=custom.end(.tomorrow,from:spring,calendar:eastern)!
        precondition(midnight.timeIntervalSince(spring)==16*3600)
        custom.customMinutes=10081
        precondition(!custom.valid && custom.end(.custom)==nil)
        d.set(try JSONEncoder().encode(custom),forKey:SnoozeSettings.key)
        // The impossible length goes back to its default. The morning time stays.
        custom.customMinutes=snoozeDefaults.customMinutes
        precondition(SnoozeSettings.restore(d)==custom)
        custom.customMinutes=10080
        custom.preferred = .custom
        precondition(custom.valid)
        var paused=StatAlertTimeline()
        func observed(_ n:Double,_ band:Band?)->Bool {
            paused.update(.cpu,rule:warning,band:band,now:n,elapsed:n,maxGap:10)
        }
        precondition(!observed(0,.warning))
        paused.interrupt()
        precondition(!paused.observePaused(.cpu,rule:warning,band:.critical))
        precondition(!observed(10,.critical) && observed(20,.critical))
        let snapshot=paused.guards(now:spring,elapsed:25)
        paused=StatAlertTimeline()
        paused.restoreGuards(snapshot,now:spring.addingTimeInterval(10),elapsed:35)
        precondition(!observed(35,.warning) && !observed(45,.critical))
        precondition(!paused.observePaused(.cpu,rule:warning,band:nil))
        precondition(paused.observePaused(.cpu,rule:warning,band:.normal))
        paused.interrupt()
        precondition(!observed(50,.critical) && !observed(60,.critical) && !observed(70,.critical))
        precondition(observed(80,.critical))
        try layoutUndo(d)
        try ruleEdits(d)
        let meter=Monitor(defaults:d)
        var redraws=0
        meter.redraw={redraws+=1}
        meter.snooze=custom
        meter.snoozeAlerts(.custom)
        precondition(meter.isSnoozed && redraws==1 && meter.snoozeUntil!.timeIntervalSinceNow>604_790)
        let restored=Monitor(defaults:d)
        precondition(restored.isSnoozed && restored.snoozeUntil==meter.snoozeUntil && restored.snooze==custom)
        restored.resumeAlerts()
        meter.resumeAlerts()
        precondition(redraws==2 && !meter.isSnoozed && !Monitor(defaults:d).isSnoozed)
        SnoozeSession(until:Date().addingTimeInterval(-10),guards:[:]).store(d)
        precondition(!Monitor(defaults:d).isSnoozed && d.data(forKey:SnoozeSession.key)==nil)
        SnoozeSession(until:Date().addingTimeInterval(0.5),guards:[:]).store(d)
        let expiring=Monitor(defaults:d)
        expiring.redraw={redraws+=1}
        precondition(expiring.isSnoozed)
        try await Task.sleep(for:.seconds(1))
        precondition(!expiring.isSnoozed && expiring.snoozeUntil==nil && redraws==3)
        print("Passed snooze presets, DST, bounds, cooldown, pause, resume, relaunch and isolated expiry")
        var o=BarOptions()
        precondition(o.valid && o.pins == [.cpu,.ram])
        precondition(o.cadence(onBattery:true)==5 && o.cadence(onBattery:false)==2)
        o.interval=30
        precondition(o.cadence(onBattery:true)==30)
        o.toggle(.gpu); o.toggle(.heat); o.toggle(.swap)
        precondition(o.pins == [.cpu,.ram,.gpu,.heat])
        o.style = .cycle
        precondition(o.displayed(5)==[.ram])
        o.pins.swapAt(0,3)
        let data=try JSONEncoder().encode(o)
        let decoded=try JSONDecoder().decode(BarOptions.self,from:data)
        precondition(decoded==o && o.displayed(4)==[.heat])
        for m in Metric.allCases { if o.pins.contains(m) {o.toggle(m)} }
        precondition(o.pins.count==1)
        o.pins = [.gpu,.gpu]
        precondition(!o.valid)
        let a=CounterSample(time:1,ticks:[100,50,150,0],traffic:[1:(100,300)])
        let b=CounterSample(time:3,ticks:[110,60,210,0],traffic:[1:(800,340),2:(800000,20000)])
        precondition(b.cpu(since:a)==25 && b.speeds(since:a)?.0==350 && b.speeds(since:a)?.1==20)
        precondition(a.cpu(since:a)==nil && a.speeds(since:a)==nil)
        // Restarted counters and interfaces without a baseline are gaps, not idle readings.
        precondition(CounterSample(time:4,traffic:[1:(10,30)]).speeds(since:b)==nil)
        precondition(CounterSample(time:4,traffic:[1:(900,30),2:(900000,30000)]).speeds(since:b)==nil)
        precondition(CounterSample(time:4,traffic:[3:(10,30)]).speeds(since:b)==nil)
        precondition(CounterSample(time:4).speeds(since:b)==nil)
        let wrap:UInt64=1<<32
        let before=CounterSample(time:1,traffic:[1:(wrap-1000,wrap-10)])
        let after=CounterSample(time:3,traffic:[1:(wrap+3000,wrap+90)])
        precondition(after.speeds(since:before)?.0==2000 && after.speeds(since:before)?.1==50)
        var processor=ProcessorGate()
        precondition(processor.read(a,since:nil)==nil && processor.read(a,since:a)==nil)
        precondition(processor.read(b,since:a)==25 && processor.read(b,since:b)==25)
        precondition(processor.read(CounterSample(time:4),since:b)==nil && processor.read(b,since:nil)==nil)
        var gate=GraphicsGate()
        precondition(gate.read(now:100,{40})==nil && gate.read(now:100.2,{0})==nil)
        precondition(gate.read(now:101,{30})==30 && gate.read(now:101.1,{0})==30 && gate.read(now:134,{12})==12)
        precondition(gate.read(now:500,{80})==nil && gate.read(now:501,{nil})==nil && gate.read(now:502,{7})==7)
        precondition(Reading.bytes(125000,bits:true)=="1.0Mb/s")
        // The dashboard must report its size before it opens, or macOS places it above the screen.
        let size=await MainActor.run {Dashboard(meter:Monitor(),configure:{},activity:{}).controller().preferredContentSize}
        precondition(size.width==393 && size.height>500,"dashboard size \(size)")
        let reader=SensorReader()
        let first=await reader.sample(gpu:false)
        precondition(first.values[.cpu]==nil && first.values[.gpu]==nil)
        try await Task.sleep(for:.seconds(0.6))
        var second=await reader.sample(gpu:true)
        // The first change of the CPU counter can take a second or more on a busy Mac.
        for _ in 0..<10 where second.values[.cpu]==nil {
            try await Task.sleep(for:.seconds(0.3))
            second=await reader.sample(gpu:true)
        }
        precondition(second.values[.cpu].map{(0...100).contains($0)} == true)
        precondition(second.values[.ram].map{(0...100).contains($0)} == true)
        let reset=await reader.sample(gpu:false,reset:true)
        precondition(reset.values[.cpu]==nil && reset.values[.down]==nil)
        print("Monitor checks passed · \(second.values.count) live readings")
        for m in Metric.allCases {print(m.rawValue,second.text(m),second.detail(m))}
    }
}
