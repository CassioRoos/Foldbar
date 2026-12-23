import AppKit
@main enum MonitorTests {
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
        let suite="FoldbarTest."+UUID().uuidString
        let d=UserDefaults(suiteName:suite)!
        defer {d.removePersistentDomain(forName:suite)}
        let old=#"{"ramPeak":"Soft red","cpuPeak":"Red to violet","hot":83,"ram":"Percentage","contrast":"Dark text","warm":55,"part":"Graphs","cpu":"Monochrome"}"#
        d.set(Data(old.utf8),forKey:"barInk")
        let upgraded=InkSettings.restore(d)
        precondition(upgraded.part == .graph && upgraded.contrast == .dark && upgraded[.cpu].mode == .mono)
        precondition(upgraded[.ram].critical==83 && upgraded[.ram].mode == .current)
        d.set(try JSONEncoder().encode(colors),forKey:InkSettings.key)
        precondition(InkSettings.restore(d)==colors)
        colors[.ram].critical=125
        d.set(try JSONEncoder().encode(colors),forKey:InkSettings.key)
        precondition(InkSettings.restore(d)[.ram]==Metric.ram.standard && InkSettings.restore(d)[.up]==colors[.up])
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
            timeline.update(m,rule:rule ?? rules[m],band:band,now:time,maxGap:10)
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
        precondition(StatAlertSettings.restore(d).enabledCount==0)
        print("Passed display fit, all 12 sustained triggers, sleep, gaps, cooldown, recovery, validation and persistence")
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
        precondition(SnoozeSettings.restore(d)==snoozeDefaults)
        custom.customMinutes=10080
        custom.preferred = .custom
        precondition(custom.valid)
        var paused=StatAlertTimeline()
        func observed(_ n:Double,_ band:Band?)->Bool {
            paused.update(.cpu,rule:warning,band:band,now:n,maxGap:10)
        }
        precondition(!observed(0,.warning))
        paused.interrupt()
        precondition(!paused.observePaused(.cpu,rule:warning,band:.critical))
        precondition(!observed(10,.critical) && observed(20,.critical))
        let snapshot=paused.guards(now:spring,uptime:25)
        paused=StatAlertTimeline()
        paused.restoreGuards(snapshot,now:spring.addingTimeInterval(10),uptime:35)
        precondition(!observed(35,.warning) && !observed(45,.critical))
        precondition(!paused.observePaused(.cpu,rule:warning,band:nil))
        precondition(paused.observePaused(.cpu,rule:warning,band:.normal))
        paused.interrupt()
        precondition(!observed(50,.critical) && !observed(60,.critical) && !observed(70,.critical))
        precondition(observed(80,.critical))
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
        precondition(CounterSample(time:4,traffic:[1:(10,30)]).speeds(since:b)?.0==0)
        precondition(Reading.bytes(125000,bits:true)=="1.0Mb/s")
        let reader=SensorReader()
        let first=await reader.sample(gpu:false)
        precondition(first.values[.cpu]==nil && first.values[.gpu]==nil)
        try await Task.sleep(for:.seconds(0.6))
        let second=await reader.sample(gpu:true)
        precondition(second.values[.cpu].map{(0...100).contains($0)} == true)
        precondition(second.values[.ram].map{(0...100).contains($0)} == true)
        let reset=await reader.sample(gpu:false,reset:true)
        precondition(reset.values[.cpu]==nil && reset.values[.down]==nil)
        print("Monitor checks passed · \(second.values.count) live readings")
        for m in Metric.allCases {print(m.rawValue,second.text(m),second.detail(m))}
    }
}
