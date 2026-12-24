import Foundation
import Darwin
import IOKit
import IOKit.ps

enum Metric:String, Codable, CaseIterable, Identifiable, Sendable {
    case cpu="CPU", ram="Memory", gpu="GPU", pressure="Memory pressure", swap="Swap used", disk="Storage free", down="Download", up="Upload", battery="Battery", heat="Thermal state", uptime="Uptime", load="Load average"
    var id:String {rawValue}
    var tag:String {
        switch self {
        case .cpu:"CPU";case .gpu:"GPU";case .ram:"RAM";case .pressure:"MEM";case .swap:"SWP";case .disk:"SSD"
        case .down:"↓";case .up:"↑";case .battery:"BAT";case .heat:"THM";case .uptime:"UP";case .load:"AVG"
        }
    }
    var icon:String {
        switch self {
        case .cpu:"cpu";case .ram:"memorychip";case .gpu:"display";case .pressure:"gauge.with.dots.needle.50percent";case .swap:"arrow.left.arrow.right";case .disk:"internaldrive";case .down:"arrow.down";case .up:"arrow.up";case .battery:"battery.75percent";case .heat:"thermometer.medium";case .uptime:"clock";case .load:"waveform.path.ecg"
        }
    }
    var explanation:String {
        switch self {
        case .cpu:"All cores · active time since the previous sample"
        case .ram:"Estimated use · anonymous, wired and compressed pages less purgeable memory"
        case .gpu:"Device utilization reported by the graphics driver"
        case .pressure:"The system’s memory pressure level. High RAM use alone can be normal."
        case .swap:"Space used to move memory to the startup disk"
        case .disk:"Free space on the data volume, excluding reclaimable space"
        case .down:"Incoming traffic on active Ethernet and Wi-Fi interfaces"
        case .up:"Outgoing traffic on active Ethernet and Wi-Fi interfaces"
        case .battery:"Internal battery charge and current power source"
        case .heat:"macOS thermal state, from nominal to critical"
        case .uptime:"Elapsed time since boot, including sleep"
        case .load:"One-minute load average"
        }
    }
}

struct Reading:Sendable {
    var values:[Metric:Double] = [:]
    var ramTotal = Double(ProcessInfo.processInfo.physicalMemory)/1073741824
    var compressed:Double?
    var diskTotal:Double?
    var onBattery = false
    var charging = false
    var time = Date()
    var slowSampleTime:TimeInterval = 0
    static func bytes(_ speed:Double, bits:Bool) -> String {
        let unit = bits ? "b" : "B"
        var value = speed * (bits ? 8:1)
        var scale = 0
        while value >= 999.5 && scale<4 { value /= 1000; scale += 1 }
        let digits = value < 10 && scale>0 ? String(format:"%.1f",value):String(Int(value.rounded()))
        return digits+["","K","M","G","T"][scale]+unit+"/s"
    }
    func text(_ m:Metric, compact:Bool = false, gigabytes:Bool = false, bits:Bool = false) -> String {
        guard let v=values[m],v.isFinite else {return "—"}
        switch m {
        case .ram where gigabytes:return String(format:compact ? "%.1fG":"%.1f GiB",v*ramTotal/100)
        case .cpu,.gpu,.ram,.battery:return String(format:"%.0f%%",v)
        case .disk:return String(format:compact ? "%.0fG":"%.0f GB",v)
        case .swap:return String(format:compact ? "%.1fG":"%.1f GiB",v)
        case .down,.up:return Self.bytes(v,bits:bits)
        case .pressure:return (compact ? ["OK","Warn","High"]:["Normal","Warning","Critical"])[Int(v)]
        case .heat:return (compact ? ["OK","Fair","Hot","High"]:["Nominal","Fair","Serious","Critical"])[Int(v)]
        case .uptime:
            let minutes = Int(v/60)
            return minutes >= 1440 ? "\(minutes/1440)d \(minutes%1440/60)h" : "\(minutes/60)h \(minutes%60)m"
        case .load:return String(format:"%.1f",v)
        }
    }
    func detail(_ m:Metric) -> String {
        guard let v=values[m] else {return "Unavailable"}
        switch m {
        case .ram:return String(format:"%.1f of %.0f GiB",v*ramTotal/100,ramTotal)
        case .cpu:return "\(ProcessInfo.processInfo.activeProcessorCount) logical cores"
        case .gpu:return "Device utilization"
        case .pressure:return compressed.map {String(format:"%.1f GiB compressed",$0)} ?? "System level"
        case .swap:return "On disk"
        case .disk:return diskTotal.map{String(format:"%.0f GB capacity",$0)} ?? "Data volume"
        case .down,.up:return "Wi-Fi + Ethernet"
        case .battery:return onBattery ? "On battery" : charging ? "Charging" : "Plugged in"
        case .heat:return "System level"
        case .uptime:return "Since startup"
        case .load:return "Last minute"
        }
    }
}

struct CounterSample:Sendable {
    let time:Double
    var ticks:[UInt32]?
    var traffic:[UInt16:(UInt64,UInt64)] = [:]
    func cpu(since old:CounterSample)->Double? {
        guard let a=old.ticks,let b=ticks,a.count==4,b.count==4 else {return nil}
        let delta = zip(b,a).map{Double($0 &- $1)}
        let all = delta.reduce(0,+)
        return all>0 ? (all-delta[Int(CPU_STATE_IDLE)])*100/all : nil
    }
    func speeds(since old:CounterSample)->(Double,Double)? {
        let dt = time-old.time
        guard dt > 0.05 else {return nil}
        var down=0.0,up=0.0
        let shared=traffic.filter{old.traffic[$0.key] != nil}
        // No comparable interface or a restarted counter is a missing sample, never 0 B/s.
        guard !shared.isEmpty else {return nil}
        for (id,now) in shared {
            guard let prev=old.traffic[id],now.0>=prev.0,now.1>=prev.1 else {return nil}
            down += Double(now.0-prev.0);up += Double(now.1-prev.1)
        }
        return (down/dt,up/dt)
    }
}

// macOS refreshes its CPU counter about once a second. Reading it again before then
// brings nothing new, which is not the same as a missing reading.
struct ProcessorGate:Sendable {
    private var value:Double?
    mutating func read(_ next:CounterSample,since old:CounterSample?)->Double? {
        if let old,next.ticks != nil,next.ticks==old.ticks {return value}
        value=old.flatMap(next.cpu(since:))
        return value
    }
}

// The driver reports use since anyone last read it. The first value covers an unknown
// period and a second read within half a second returns 0, so neither is shown.
struct GraphicsGate:Sendable {
    private var last = -Double.infinity
    private var value:Double?
    mutating func read(now:Double,_ driver:()->Double?)->Double? {
        let gap=now-last
        guard gap>=0.5 else {return value}
        last=now
        let latest=driver()
        value=gap>60 ? nil:latest
        return value
    }
}

// All OS queries run off the UI thread. No shell subprocesses, packets or per-app data.
actor SensorReader {
    private var baseline:CounterSample?
    private var slowAt = -Double.infinity
    private var cached = Reading()
    private var graphics = GraphicsGate()
    private var processor = ProcessorGate()
    private static let host = mach_host_self()
    private static let gib = 1073741824.0
    private static func ticks() -> [UInt32]? {
        var value = host_cpu_load_info_data_t()
        var n = mach_msg_type_number_t(MemoryLayout.size(ofValue:value)/MemoryLayout<integer_t>.size)
        let capacity=Int(n)
        let result = withUnsafeMutablePointer(to:&value) { ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:capacity) {
                host_statistics(host,HOST_CPU_LOAD_INFO,$0,&n)
            }
        }
        guard result == KERN_SUCCESS else {return nil}
        let t=value.cpu_ticks
        return [t.0,t.1,t.2,t.3]
    }
    private static func memory(_ reading:inout Reading) {
        var info = vm_statistics64_data_t()
        var n = mach_msg_type_number_t(MemoryLayout.size(ofValue:info)/MemoryLayout<integer_t>.size)
        let capacity=Int(n)
        let result = withUnsafeMutablePointer(to:&info){ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:capacity) {
                host_statistics64(host,HOST_VM_INFO64,$0,&n)
            }
        }
        if result == KERN_SUCCESS {
            let page=Double(getpagesize())/gib
            let pages = Double(info.internal_page_count)+Double(info.wire_count)+Double(info.compressor_page_count)-Double(info.purgeable_count)
            reading.values[.ram]=min(100,max(0,pages*page*100/reading.ramTotal))
            reading.compressed=Double(info.compressor_page_count)*page
        }
        var pressure:Int32 = 0
        var length = MemoryLayout.size(ofValue:pressure)
        if sysctlbyname("kern.memorystatus_vm_pressure_level",&pressure,&length,nil,0)==0 {
            reading.values[.pressure] = [1:0.0,2:1.0,4:2.0][pressure]
        }
        var swap = xsw_usage()
        length = MemoryLayout.size(ofValue:swap)
        if sysctlbyname("vm.swapusage",&swap,&length,nil,0)==0 {reading.values[.swap]=Double(swap.xsu_used)/gib}
    }
    // NET_RT_IFLIST2 wraps its byte counters at 4 GiB. This table keeps all 64 bits.
    private static func network()->[UInt16:(UInt64,UInt64)]? {
        guard let list=if_nameindex() else {return nil}
        defer {if_freenameindex(list)}
        var result:[UInt16:(UInt64,UInt64)] = [:]
        var next=list
        while let name=next.pointee.if_name {
            let index=next.pointee.if_index
            next += 1
            guard name[0]==101,name[1]==110,(48...57).contains(name[2]),let id=UInt16(exactly:index) else {continue}
            var mib:[Int32]=[CTL_NET,PF_LINK,NETLINK_GENERIC,IFMIB_IFDATA,Int32(id),IFDATA_GENERAL]
            var row=ifmibdata()
            var length=MemoryLayout.size(ofValue:row)
            guard sysctl(&mib,6,&row,&length,nil,0)==0,row.ifmd_flags & UInt32(IFF_UP) != 0 else {continue}
            result[id]=(row.ifmd_data.ifi_ibytes,row.ifmd_data.ifi_obytes)
        }
        return result
    }
    private static func gpu()->Double? {
        let gpu=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOAccelerator"))
        guard gpu != 0 else {return nil}
        defer {IOObjectRelease(gpu)}
        guard let stats=IORegistryEntryCreateCFProperty(gpu,"PerformanceStatistics" as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? [String:Any],
              let n=stats["Device Utilization %"] as? NSNumber, (0...100).contains(n.doubleValue) else {return nil}
        return n.doubleValue
    }
    private func slow() {
        cached = Reading()
        if let fs=try? FileManager.default.attributesOfFileSystem(forPath:"/System/Volumes/Data"),
           let total=fs[.systemSize] as? NSNumber,let free=fs[.systemFreeSize] as? NSNumber {
            cached.diskTotal=total.doubleValue/1_000_000_000
            cached.values[.disk]=free.doubleValue/1_000_000_000
        }
        var boot=timeval()
        var size=MemoryLayout.size(ofValue:boot)
        if sysctlbyname("kern.boottime",&boot,&size,nil,0)==0 {cached.values[.uptime]=Double(boot.tv_sec)}
        guard let blob=IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources=IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {return}
        for src in sources {
            guard let source=IOPSGetPowerSourceDescription(blob,src)?.takeUnretainedValue() as? [String:Any],
                  source[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current=source[kIOPSCurrentCapacityKey] as? NSNumber,let maxCap=source[kIOPSMaxCapacityKey] as? NSNumber,maxCap.doubleValue>0 else {continue}
            cached.values[.battery]=current.doubleValue*100/maxCap.doubleValue
            cached.onBattery=source[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue
            cached.charging=source[kIOPSIsChargingKey] as? Bool ?? false
            break
        }
    }
    private func readGraphics()->Double? {
        graphics.read(now:ProcessInfo.processInfo.systemUptime,Self.gpu)
    }
    func graphicsSample() async->Double? {
        if let value=readGraphics() {return value}
        try? await Task.sleep(for:.seconds(0.6))
        return readGraphics()
    }
    func sample(gpu:Bool, reset:Bool=false)->Reading {
        let now=ProcessInfo.processInfo.systemUptime
        if reset {baseline=nil}
        if reset || now-slowAt>=15 {slow();slowAt=now}
        var result=cached
        result.slowSampleTime=slowAt
        result.time=Date()
        if let boot=cached.values[.uptime] {result.values[.uptime]=result.time.timeIntervalSince1970-boot}
        let net=Self.network()
        let next=CounterSample(time:now,ticks:Self.ticks(),traffic:net ?? [:])
        result.values[.cpu]=processor.read(next,since:baseline)
        if let last=baseline {
            if net != nil,let speeds=next.speeds(since:last) {result.values[.down]=speeds.0;result.values[.up]=speeds.1}
        }
        baseline=next
        Self.memory(&result)
        if gpu {result.values[.gpu]=readGraphics()}
        let heat=ProcessInfo.processInfo.thermalState.rawValue
        if (0...3).contains(heat) {result.values[.heat]=Double(heat)}
        var load=0.0
        if getloadavg(&load,1)==1 {result.values[.load]=load}
        return result
    }
}
