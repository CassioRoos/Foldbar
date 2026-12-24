import AppKit
import SwiftUI

enum ColorPart:String,Codable,CaseIterable {case both="Both",number="Numbers",graph="Graphs"}
enum BarContrast:String,Codable,CaseIterable {case auto="Automatic",light="Light text",dark="Dark text"}
enum ColorRule:String,Codable {
    case current="Thresholds", average="3-sample average", pressure="Memory pressure", fixed="Fixed color", mono="Monochrome"
    var bands:Bool {self != .mono && self != .fixed}
}
enum Band:Int,CaseIterable {
    case normal,warning,critical
    var name:String {["Normal","Warning","Critical"][rawValue]}
    var icon:String {["checkmark.circle","exclamationmark.triangle","exclamationmark.octagon.fill"][rawValue]}
}
// Color marks the icon only, so the message keeps full contrast in both appearances.
struct WarningIcon:View {
    var body:some View {
        Image(systemName:"exclamationmark.triangle.fill").symbolRenderingMode(.palette)
            .foregroundStyle(.black,.orange).accessibilityLabel("Needs attention")
    }
}
struct WarningLabel:View {
    let text:String
    init(_ text:String) {self.text=text}
    var body:some View {
        HStack(alignment:.firstTextBaseline,spacing:7) {
            WarningIcon()
            Text(text).foregroundStyle(.primary).fixedSize(horizontal:false,vertical:true)
        }.accessibilityElement(children:.combine)
    }
}
struct RGB:Equatable,Codable {
    let hex:Int
    init(_ hex:Int){ self.hex=hex & 0xffffff }
    init?(_ color:Color) {
        guard let c=NSColor(color).usingColorSpace(.sRGB) else {return nil}
        func byte(_ n:CGFloat)->Int {Int((min(1,max(0,n))*255).rounded())}
        self.init(byte(c.redComponent)<<16 | byte(c.greenComponent)<<8 | byte(c.blueComponent))
    }
    var label:String {String(format:"#%06X",hex)}
    private var r:Double {Double((hex>>16)&255)/255}
    private var g:Double {Double((hex>>8)&255)/255}
    private var b:Double {Double(hex&255)/255}
    var ink:NSColor {NSColor(srgbRed:r,green:g,blue:b,alpha:1)}
    var color:Color {Color(red:r,green:g,blue:b)}
    func blend(_ other:RGB,_ f:Double)->RGB {
        let t=min(1,max(0,f))
        func channel(_ a:Double,_ b:Double)->Int {Int(((a+(b-a)*t)*255).rounded())}
        return RGB(channel(r,other.r)<<16 | channel(g,other.g)<<8 | channel(b,other.b))
    }
    // Preserve the chosen color if it already has sufficient contrast on the reference surface.
    func foreground(light:Bool)->RGB {
        func linear(_ n:Double)->Double {n<=0.04045 ? n/12.92:pow((n+0.055)/1.055,2.4)}
        var c=self
        for step in 1...10 {
            let lum=0.2126*linear(c.r)+0.7152*linear(c.g)+0.0722*linear(c.b)
            if light ? lum >= 0.32 : lum <= 0.14 {break}
            c=blend(RGB(light ? 0xffffff:0),Double(step)/10)
        }
        return c
    }
}

extension Metric {
    var lowIsWorse:Bool {self == .battery || self == .disk}
    var percent:Bool {[Metric.cpu,.ram,.gpu,.battery].contains(self)}
    var unit:String {
        switch self {
        case .swap:"GiB"
        case .disk:"GB free"
        case .up,.down:"MB/s"
        case .uptime:"hours"
        case .load:"load"
        default:percent ? "%" : ""
        }
    }
    var divisor:Double {self == .uptime ? 3600 : (self == .up || self == .down) ? 1_000_000:1}
    var modes:[ColorRule] {
        let special:[ColorRule] = self == .cpu ? [.average] : self == .ram ? [.pressure] : []
        return special + [.current,.fixed,.mono]
    }
    var standard:StatRule {
        switch self {
        case .cpu:StatRule(.average,70,90)
        case .ram:StatRule(.pressure,80,95)
        case .gpu:StatRule(.current,70,90)
        case .pressure:StatRule(.current,1,2)
        case .heat:StatRule(.current,2,3)
        case .swap:StatRule(.current,2,6)
        case .disk:StatRule(.current,50,20)
        case .battery:StatRule(.current,20,10)
        case .up,.down:StatRule(.mono,10,50)
        case .uptime:StatRule(.mono,24,168)
        case .load:StatRule(.current,Double(ProcessInfo.processInfo.activeProcessorCount),Double(ProcessInfo.processInfo.activeProcessorCount)*1.5)
        }
    }
}

struct StatRule:Codable,Equatable {
    static let traffic=[RGB(0x6BDEA2),RGB(0xFFDB65),RGB(0xFF858A)]
    var mode:ColorRule
    var warning:Double
    var critical:Double
    var colors=traffic
    var violetPeak=false
    init(_ mode:ColorRule,_ warning:Double,_ critical:Double) {
        self.mode=mode;self.warning=warning;self.critical=critical
    }
    func valid(_ m:Metric)->Bool {
        guard m.modes.contains(mode),colors.count==3,colors.allSatisfy({(0...0xffffff).contains($0.hex)}),
              warning.isFinite,critical.isFinite,min(warning,critical)>=0,
              !m.percent || max(warning,critical)<=100 else {return false}
        if m == .pressure {return warning==1 && critical==2}
        if m == .heat {return [1,2].contains(warning) && [2,3].contains(critical) && warning<critical}
        return m.lowIsWorse ? critical < warning : warning < critical
    }
    func level(_ m:Metric,value:Double?,average:Double?,pressure:Double?)->Double? {
        guard let value,value.isFinite else {return nil}
        if mode == .pressure {return pressure}
        if mode == .average {return average ?? value}
        return value/m.divisor
    }
    func band(_ m:Metric,_ level:Double?)->Band? {
        guard mode.bands,let n=level,n.isFinite else {return nil}
        if mode == .pressure {return n>=2 ? .critical : n>=1 ? .warning:.normal}
        if m.lowIsWorse {return n<=critical ? .critical : n<=warning ? .warning:.normal}
        return n>=critical ? .critical : n>=warning ? .warning:.normal
    }
    func tint(_ m:Metric,_ level:Double?,light:Bool)->RGB? {
        guard mode != .mono,let level,level.isFinite else {return nil}
        let band=band(m,level) ?? .normal
        var color=colors[band.rawValue]
        if violetPeak && band == .critical && m.percent && !m.lowIsWorse && mode != .pressure && critical<100 {
            color=color.blend(RGB(0xDB9BFF),(level-critical)/(100-critical))
        }
        return color.foreground(light:light)
    }
}

struct InkSettings:Codable,Equatable {
    static let key="statColorsV2"
    private var rules:[String:StatRule]=[:]
    var part:ColorPart = .both
    var contrast:BarContrast = .auto
    subscript(_ m:Metric)->StatRule {
        get {rules[m.rawValue] ?? m.standard}
        set {rules[m.rawValue]=newValue}
    }
    var valid:Bool {
        rules.allSatisfy {key,value in
            guard let metric=Metric(rawValue:key) else {return false}
            return value.valid(metric)
        }
    }
    static func restore(_ defaults:UserDefaults = .standard)->Self {
        if let data=defaults.data(forKey:key) {
            // List every rule so a missing field inside one is filled as well.
            var base=Self()
            for m in Metric.allCases {base[m]=m.standard}
            if var saved=SavedData.decode(data,filling:base) {
                if !saved.valid {
                    SavedData.setAside(data,key:key,in:defaults)
                    saved.rules=saved.rules.filter{name,rule in Metric(rawValue:name).map(rule.valid) ?? false}
                }
                return saved
            }
            SavedData.setAside(data,key:key,in:defaults)
        }
        // Preserve explicit 2.6 overrides. The old default pair gets the new health palette.
        struct Legacy:Decodable {
            var cpu,ram,cpuPeak,ramPeak:String
            var warm,hot:Double
            var part:ColorPart
            var contrast:BarContrast
        }
        var result=Self()
        if let data=defaults.data(forKey:"barInk"),let old=try? JSONDecoder().decode(Legacy.self,from:data) {
            result.part=old.part;result.contrast=old.contrast
            for m in [Metric.cpu,.ram] {
                let mode=m == .cpu ? old.cpu:old.ram
                let peak=m == .cpu ? old.cpuPeak:old.ramPeak
                var rule=m.standard
                if mode=="Monochrome" {rule.mode = .mono}
                if mode=="Percentage" {rule.mode = .current}
                if old.warm != 50 || old.hot != 85 {rule.warning=old.warm;rule.critical=old.hot}
                if peak != (m == .cpu ? "Red to violet":"Soft red") {
                    rule.colors=[RGB(0xFFF2B8),RGB(0xFFDC62),RGB(peak=="Amber" ? 0xFFAE64 : peak=="Red to violet" ? 0xDB9BFF:0xFF9695)]
                }
                if rule.valid(m) {result[m]=rule}
            }
        }
        return result
    }
    func tint(_ m:Metric,value:Double?,average:Double?,pressure:Double?,light:Bool)->RGB? {
        let r=self[m]
        return r.tint(m,r.level(m,value:value,average:average,pressure:pressure),light:light)
    }
}
