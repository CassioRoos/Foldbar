import SwiftUI
import AppKit

enum BarStyle:String,Codable,CaseIterable {
    case stacked="Stacked", row="Inline", cycle="Rotate"
}
struct BarOptions:Codable,Equatable {
    static let key="barOptions"
    var enabled=true
    var pins:[Metric]=[.cpu,.ram]
    var style:BarStyle = .stacked
    var graphs=true
    var icons=false
    var interval=2
    var economical=true
    var ramGB=false
    var bits=false
    var rotateEvery=10
    var valid:Bool {
        !pins.isEmpty && pins.count<=4 && Set(pins).count==pins.count &&
        [1,2,5,10,30].contains(interval) && [5,10,20,30].contains(rotateEvery)
    }
    static func restore(_ defaults:UserDefaults = .standard)->BarOptions {
        guard let data=defaults.data(forKey:key) else {return Self()}
        if let saved=SavedData.decode(data,filling:Self()),saved.valid {return saved}
        SavedData.setAside(data,key:key,in:defaults)
        return Self()
    }
    func cadence(onBattery:Bool)->Int {economical && onBattery ? max(5,interval):interval}
    func displayed(_ index:Int)->[Metric] {style == .cycle ? [pins[index % pins.count]]:pins}
    mutating func toggle(_ m:Metric) {
        if pins.contains(m) {
            if pins.count>1 {pins.removeAll{$0==m}}
        } else if pins.count<4 {pins.append(m)}
    }
}

@MainActor final class Monitor:ObservableObject {
    var onAlert:((String,Bool)->Void)?
    private var timeline=StatAlertTimeline()
    private var lastSlowSample:TimeInterval?
    private let defaults:UserDefaults
    private var snoozeTimer:Timer?
    @Published private(set) var snoozeUntil:Date?
    @Published var snooze:SnoozeSettings {
        didSet {
            guard snooze != oldValue,snooze.valid else {return}
            if let data=try? JSONEncoder().encode(snooze) {defaults.set(data,forKey:SnoozeSettings.key)}
        }
    }
    var isSnoozed:Bool {snoozeUntil.map{$0>Date()} ?? false}
    var snoozeSummary:String {
        guard isSnoozed,let deadline=snoozeUntil else {return "Stat alerts active"}
        return SnoozeSettings.summary(deadline)
    }
    init(defaults:UserDefaults = .standard) {
        self.defaults=defaults
        self.snooze=SnoozeSettings.restore(defaults)
        self.alerts=StatAlertSettings.restore(defaults)
        self.ink=InkSettings.restore(defaults)
        self.options=BarOptions.restore(defaults)
        if let session=SnoozeSession.restore(defaults) {
            timeline.restoreGuards(session.guards)
            if session.until>Date() {
                snoozeUntil=session.until
                scheduleResume()
            } else {defaults.removeObject(forKey:SnoozeSession.key)}
        }
    }
    func snoozeAlerts(_ preset:SnoozePreset) {
        guard let end=snooze.end(preset) else {return}
        timeline.interrupt()
        snoozeUntil=end
        saveSnooze()
        scheduleResume()
        redraw?()
    }
    func resumeAlerts() {
        guard snoozeUntil != nil else {return}
        snoozeTimer?.invalidate()
        snoozeTimer=nil
        timeline.interrupt()
        snoozeUntil=nil
        defaults.removeObject(forKey:SnoozeSession.key)
        redraw?()
    }
    private func saveSnooze() {
        if let until=snoozeUntil {
            SnoozeSession(until:until,guards:timeline.guards()).store(defaults)
        }
    }
    private func scheduleResume() {
        snoozeTimer?.invalidate()
        guard let deadline=snoozeUntil else {return}
        guard deadline>Date() else {resumeAlerts();return}
        let timer=Timer(fire:deadline,interval:0,repeats:false) { [weak self] _ in
            MainActor.assumeIsolated {self?.scheduleResume()}
        }
        RunLoop.main.add(timer,forMode:.common)
        snoozeTimer=timer
    }
    @Published var alerts:StatAlertSettings {
        didSet {
            guard alerts != oldValue else {return}
            // A new duration or cooldown applies to the current incident. It never resends it.
            for m in Metric.allCases where alerts[m].trigger != oldValue[m].trigger {timeline.clear(m)}
            saveSnooze()
            if let data=try? JSONEncoder().encode(alerts) {defaults.set(data,forKey:StatAlertSettings.key)}
            reschedule()
        }
    }
    @Published var ink:InkSettings {
        didSet {
            if ink != oldValue {
                for m in Metric.allCases {
                    let before=oldValue[m].alertRule
                    let after=ink[m].alertRule
                    if before.mode != after.mode || before.warning != after.warning || before.critical != after.critical {
                        timeline.clear(m)
                    }
                }
                saveSnooze()
                if let data=try? JSONEncoder().encode(ink) {defaults.set(data,forKey:InkSettings.key)}
                redraw?()
            }
        }
    }
    @Published var options:BarOptions {
        didSet {
            guard options != oldValue else {return}
            if let data=try? JSONEncoder().encode(options) {defaults.set(data,forKey:BarOptions.key)}
            undoOptions=nil
            index=0
            reschedule()
            redraw?()
        }
    }
    // One step back for a preset or reset. Any later change to the bar options drops it.
    @Published private(set) var undoOptions:BarOptions?
    func replaceOptions(_ next:BarOptions) {
        guard next.valid,next != options else {return}
        let previous=options
        options=next
        undoOptions=previous
    }
    func undoReplacement() {
        if let previous=undoOptions {options=previous}
    }
    func forgetReplacement() {undoOptions=nil}
    @Published private(set) var reading=Reading()
    @Published private(set) var index=0
    private(set) var history:[Metric:[Double]]=[:]
    private let reader=SensorReader()
    private var clock:Timer?
    private var rotation:Timer?
    @Published var fit:BarFit = .full
    var compacted:Bool {fit == .compact}
    private var pending=false
    private var active=false
    private var sleeping=false
    private var needsReset=true
    private var boost:Bool {details || configuring}
    private var sampling:Bool {options.enabled || boost || alerts.enabledCount>0}
    private var needsGPU:Bool {boost || (options.enabled && options.pins.contains(.gpu)) || alerts[.gpu].trigger != .off}
    var details=false {didSet{if details != oldValue {reschedule()}}}
    var configuring=false {didSet{if configuring != oldValue {reschedule()}}}
    var redraw:(()->Void)?
    var period:Int {options.cadence(onBattery:reading.onBattery)}
    func start() {
        active=true
        let events=NSWorkspace.shared.notificationCenter
        events.addObserver(self,selector:#selector(sleep),name:NSWorkspace.willSleepNotification,object:nil)
        events.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
        reschedule()
    }
    @objc private func sleep(){sleeping=true;reschedule()}
    @objc private func wake(){sleeping=false;scheduleResume();reschedule()}
    private func reschedule() {
        guard active,!sleeping,sampling else {
            timeline.interrupt()
            clock?.invalidate();clock=nil
            rotation?.invalidate();rotation=nil
            needsReset=true
            return
        }
        let rotate=options.enabled && options.style == .cycle && options.pins.count>1
        if !rotate || rotation?.timeInterval != Double(options.rotateEvery) {rotation?.invalidate();rotation=nil}
        if rotate && rotation == nil {
            let t=Timer(timeInterval:Double(options.rotateEvery),repeats:true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else {return}
                    self.index=(self.index+1)%self.options.pins.count
                    self.redraw?()
                }
            }
            RunLoop.main.add(t,forMode:.common)
            rotation=t
        }
        if clock?.timeInterval == Double(period) {
            readGraphics()
            return
        }
        clock?.invalidate()
        let t=Timer(timeInterval:Double(period),repeats:true){ [weak self] _ in
            MainActor.assumeIsolated {self?.takeSample()}
        }
        t.tolerance=Double(period)*0.12
        RunLoop.main.add(t,forMode:.common)
        clock=t
        if needsReset {takeSample()} else {readGraphics()}
    }
    private func readGraphics() {
        guard needsGPU,reading.values[.gpu]==nil else {return}
        Task {
            guard let gpu=await reader.graphicsSample(),!sleeping,
                  needsGPU,reading.values[.gpu]==nil else {return}
            reading.values[.gpu]=gpu
            redraw?()
        }
    }
    private func takeSample() {
        guard !pending,!sleeping,sampling else {return}
        pending=true
        let includeGPU=needsGPU
        let reset=needsReset
        needsReset=false
        Task {
            let result=await reader.sample(gpu:includeGPU,reset:reset)
            pending=false
            guard !sleeping,sampling else {return}
            if needsReset {takeSample();return}
            let oldPeriod=period
            if reset {history.removeAll()}
            for m in Metric.allCases {
                guard let v=result.values[m] else {if m == .gpu && !includeGPU {history[m]=nil};continue}
                history[m,default:[]].append(v)
                if history[m]!.count>60 {history[m]!.removeFirst()}
            }
            reading=result
            processAlerts()
            redraw?()
            if oldPeriod != period {reschedule()}
            if reset {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.75) { [weak self] in self?.takeSample() }
            }
        }
    }
    private func processAlerts() {
        let freshSlowSample=lastSlowSample != reading.slowSampleTime
        lastSlowSample=reading.slowSampleTime
        if snoozeUntil != nil && !isSnoozed {resumeAlerts()}
        guard alerts.enabledCount>0 else {return}
        let paused=isSnoozed
        var guardChanged=false
        let now=ProcessInfo.processInfo.systemUptime
        let elapsed=StatAlertTimeline.elapsed
        for m in Metric.allCases {
            let rule=alerts[m]
            guard rule.trigger != .off else {continue}
            let thresholds=ink[m].alertRule
            let band=rule.observed(m,thresholds.band(m,level(m,thresholds)),onBattery:reading.onBattery)
            let slow=m == .battery || m == .disk
            let cadence=Double(period)
            // Cached disk and battery values cannot confirm an interval on their own.
            if slow && !freshSlowSample {continue}
            if paused {
                // Remember only observed recoveries. A paused sample cannot
                // start a qualifying interval or enqueue an alert.
                if timeline.observePaused(m,rule:rule,band:band) {guardChanged=true}
                continue
            }
            guard timeline.update(m,rule:rule,band:band,now:now,elapsed:elapsed,
                                  maxGap:slow ? 16+cadence*1.5:cadence*1.6+0.5),let band else {continue}
            let condition=rule.trigger == .critical ? "Critical" : "Warning or higher"
            let status=condition+" · "+StatAlertRule.interval(rule.duration)
            let name=thresholds.mode == .pressure ? "RAM pressure" : m.rawValue
            let escalated=band == .critical && rule.trigger == .warning
            onAlert?(name+" · "+status+(escalated ? " · Now critical":""),band == .critical)
        }
        if guardChanged {saveSnooze()}
    }
    func text(_ m:Metric,compact:Bool=true)->String {
        reading.text(m,compact:compact,gigabytes:options.ramGB,bits:options.bits)
    }
    var average:Double? {
        guard let samples=history[.cpu]?.suffix(3),!samples.isEmpty else {return nil}
        return samples.reduce(0,+)/Double(samples.count)
    }
    func level(_ m:Metric,_ rule:StatRule)->Double? {
        rule.level(m,value:reading.values[m],average:average,pressure:reading.values[.pressure])
    }
    func band(_ m:Metric)->Band? {ink[m].band(m,level(m,ink[m]))}
    func tint(_ m:Metric,light:Bool)->Color? {ink[m].tint(m,level(m,ink[m]),light:light)?.color}
    func description(_ m:Metric)->String {
        let status=band(m).map{" · "+$0.name} ?? ""
        return m.rawValue+" "+text(m,compact:false)+status
    }
    var summary:String {options.pins.map{description($0)}.joined(separator:" · ")}
    func series(_ m:Metric,limit:Int=60)->[Double] {
        let values=(history[m] ?? []).suffix(limit)
        let peak:Double = switch m {
        case .ram,.battery,.cpu,.gpu:100
        case .pressure:2
        case .heat:3
        case .disk:reading.diskTotal ?? 1
        default:max(1,values.max() ?? 1)
        }
        return values.map{min(1,max(0,$0/peak))}
    }
    // Spoken summary of a chart, in the same units as the reading.
    func trend(_ m:Metric)->String {
        guard let samples=history[m],samples.count>1,let low=samples.min(),let high=samples.max() else {return "No history yet"}
        func label(_ value:Double)->String {
            var copy=reading
            copy.values[m]=value
            return copy.text(m,gigabytes:options.ramGB,bits:options.bits)
        }
        return label(low)==label(high) ? "Steady at "+label(low):"Recent range "+label(low)+" to "+label(high)
    }
    // Column widths are reserved for the largest value so surrounding icons stay still.
    func image(compact:Bool=false,light:Bool=true,preview:Bool=false) -> NSImage {
        var options=self.options
        if compact {
            options.graphs=false
            options.icons=true
            if options.style != .cycle {options.style = .stacked}
        }
        let keys=options.displayed(index)
        let two=options.style == .stacked && keys.count>1
        let font=NSFont.monospacedDigitSystemFont(ofSize:two ? 9.3:11.5,weight:.medium)
        let tagFont=NSFont.systemFont(ofSize:two ? 8.3:9.5,weight:.semibold)
        let labelWidth:CGFloat = options.icons ? 12:(two ? 21:25)
        let graphWidth:CGFloat = options.graphs ? 29:0
        func reserved(_ m:Metric)->CGFloat {
            switch m {
            case .cpu,.gpu,.battery:return 31
            case .ram:return options.ramGB ? 42:31
            case .pressure,.heat,.load:return 39
            case .disk,.swap:return 48
            default:return 57
            }
        }
        let rows=two ? 2:1
        let widthKeys = options.style == .cycle ? options.pins:keys
        let columns=(keys.count+rows-1)/rows
        var widths=[CGFloat]()
        for c in 0..<columns {
            let group=options.style == .cycle ? widthKeys : Array(keys.dropFirst(c*rows).prefix(rows))
            let longest=group.map(reserved).max() ?? 31
            widths.append(labelWidth+ceil(longest*(two ? 0.82:1))+graphWidth+4)
        }
        let w=widths.reduce(0,+)+CGFloat(columns-1)*7
        let labels=keys.map {text($0)}
        let mean=average
        let colors=keys.map{ink.tint($0,value:reading.values[$0],average:mean,pressure:reading.values[.pressure],light:light)?.ink}
        let part=ink.part
        let template = !preview && ink.contrast == .auto && (!colors.contains{$0 != nil} || (part == .graph && !options.graphs))
        let base:NSColor = light && !template ? .white:.black
        let values=keys.map{series($0,limit:24)}
        let symbolList:[NSImage?]=keys.map{options.icons ? NSImage(systemSymbolName:$0.icon,accessibilityDescription:nil):nil}
        let image=NSImage(size:NSSize(width:w,height:22),flipped:false){_ in
            func paint(_ s:String,_ f:NSFont,_ x:CGFloat,_ mid:CGFloat,_ right:Bool,_ alpha:CGFloat,_ color:NSColor) {
                var attr:[NSAttributedString.Key:Any]=[.font:f,.foregroundColor:color.withAlphaComponent(alpha)]
                if !template && light {
                    let shadow=NSShadow()
                    shadow.shadowOffset=NSSize(width:0,height:-0.4)
                    shadow.shadowBlurRadius=1.3
                    shadow.shadowColor=NSColor.black.withAlphaComponent(0.45)
                    attr[.shadow]=shadow
                }
                let t=s as NSString
                let size=t.size(withAttributes:attr)
                t.draw(at:NSPoint(x:right ? x-size.width:x,y:mid-size.height/2),withAttributes:attr)
            }
            var x:CGFloat=0
            for i in keys.indices {
                let c=i/rows
                let middle:CGFloat = two && (i%2 != 0 || i+1<keys.count) ? (i%2==0 ? 16.3:5.7):11
                let end=x+widths[c]
                if options.icons,let symbol=symbolList[i] {
                    let side:CGFloat=two ? 10:12
                    let icon=symbol.withSymbolConfiguration(.init(hierarchicalColor:base)) ?? symbol
                    icon.draw(in:NSRect(x:x,y:middle-side/2,width:side,height:side),from:.zero,operation:.sourceOver,fraction:1)
                } else {paint(keys[i].tag,tagFont,x,middle,false,0.88,base)}
                let tint=colors[i] ?? base
                paint(labels[i],font,end-graphWidth-1,middle,true,1,part == .graph ? base:tint)
                if options.graphs {
                    let history=values[i]
                    let h:CGFloat=two ? 7:13
                    let line=NSBezierPath()
                    for j in history.indices {
                        let y=middle-h/2+CGFloat(history[j])*h
                        let pos=NSPoint(x:end-25+23*CGFloat(j)/CGFloat(max(history.count-1,1)),y:y)
                        if j==0 {line.move(to:pos)} else {line.line(to:pos)}
                    }
                    (part == .number ? base:tint).withAlphaComponent(0.95).setStroke()
                    line.lineWidth=1.1;line.lineJoinStyle = .round;line.stroke()
                }
                if i%rows==rows-1 {x=end+7}
            }
            return true
        }
        image.isTemplate=template
        return image
    }
}
