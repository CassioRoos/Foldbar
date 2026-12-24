import SwiftUI
import AppKit

struct InkEditor:View {
    @ObservedObject var meter:Monitor
    @Environment(\.dismiss) private var dismiss
    @State private var draft:InkSettings
    @State private var metric=Metric.cpu
    @State private var warnText:String?
    @State private var highText:String?
    init(meter:Monitor) {
        self.meter=meter
        _draft=State(initialValue:meter.ink)
    }
    private var rule:StatRule {draft[metric]}
    private var pressure:Bool {metric == .pressure || rule.mode == .pressure}
    private var numeric:Bool {rule.mode.bands && !pressure && metric != .heat}
    private var level:Double? {meter.level(metric,rule)}
    private var band:Band? {rule.band(metric,level)}
    private var hint:String {
        if level == nil {return "Waiting for data"}
        if let band {return band.name}
        return rule.mode.rawValue
    }
    private var explanation:String {
        if rule.mode == .mono {return "Uses the system text color. Choose Thresholds to set your own limits."}
        if rule.mode == .fixed {return "Use one color at every level. Missing readings stay neutral."}
        if pressure {return "macOS sets the three pressure levels. Pick a color for each state."}
        if metric == .heat {return "Choose the first thermal state for each band. macOS reports four states."}
        if rule.mode == .average {return "The number is live. Color follows the last three CPU readings."}
        if metric == .ram {return "Use the percentage of memory in use, even when displaying GiB."}
        if metric == .up || metric == .down {return "Limits are in megabytes per second, even when displaying bits."}
        if metric.lowIsWorse {return "Color changes at or below each limit. Lower values are more urgent."}
        return "Color changes at or above each limit. Higher values move up a band."
    }
    private func number(_ n:Double)->String {String(n).replacingOccurrences(of:"\\.0$",with:"",options:.regularExpression)}
    private func parse(_ s:String)->Double? {
        Double(s.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:"."))
    }
    private var candidate:StatRule? {
        var v=rule
        if numeric {
            guard let a=parse(warnText ?? number(v.warning)),let b=parse(highText ?? number(v.critical)) else {return nil}
            v.warning=a;v.critical=b
        }
        return v.valid(metric) ? v:nil
    }
    private func clearFields(){warnText=nil;highText=nil}
    private func replace(_ v:StatRule){clearFields();draft[metric]=v}
    private func threshold(_ warning:Bool)->Binding<String> {
        Binding(get:{warning ? warnText ?? number(rule.warning) : highText ?? number(rule.critical)},set:{text in
            if warning {warnText=text} else {highText=text}
            if let next=candidate {draft[metric]=next}
        })
    }
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text("Stat colors").font(.title2.bold())
                Spacer()
                Menu("All readings") {
                    Button("Restore recommended settings"){clearFields();draft=InkSettings()}
                    Button("Use monochrome for all"){
                        clearFields()
                        for m in Metric.allCases {draft[m].mode = .mono}
                    }
                    Button("Use green, yellow and red for all"){
                        clearFields()
                        for m in Metric.allCases {
                            var r=draft[m]
                            if !r.mode.bands {r.mode=m.standard.mode.bands ? m.standard.mode:.current}
                            r.colors=StatRule.traffic;r.violetPeak=false;draft[m]=r
                        }
                    }
                }.frame(width:142)
            }
            HStack(alignment:.top,spacing:18) {
                sidebar
                Divider()
                VStack(alignment:.leading,spacing:14) {
                    preview
                    HStack {
                        Picker("Color by",selection:Binding(get:{rule.mode},set:{mode in
                            clearFields();draft[metric].mode=mode
                        })) {
                            ForEach(metric.modes,id:\.self){ mode in
                                Text(mode == .current && metric == .pressure ? "macOS levels" : mode == .current && metric == .ram ? "Percentage" : mode.rawValue).tag(mode)
                            }
                        }.frame(width:239).disabled(candidate==nil)
                        Spacer()
                        palette
                    }
                    Text(explanation).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    if rule.mode != .mono {
                        VStack(spacing:0) {
                            row(.normal)
                            if rule.mode.bands {
                                Divider()
                                row(.warning)
                                Divider()
                                row(.critical)
                            }
                        }.padding(.horizontal,12).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:12))
                        if candidate == nil {
                            WarningLabel(metric.lowIsWorse ? "Critical must be below Warning." : "Warning must be below Critical.").font(.callout)
                            Text(metric.percent ? "Use numbers from 0 to 100." : "Enter two nonnegative numbers.").font(.caption)
                        } else if rule.mode.bands && !pressure && metric.percent && !metric.lowIsWorse {
                            Toggle("Fade from critical color to violet at 100%",isOn:$draft[metric].violetPeak)
                                .font(.callout).disabled(rule.critical>=100)
                        }
                    }
                    Spacer(minLength:0)
                    HStack {
                        Button("Reset "+metric.rawValue){replace(metric.standard)}
                        Spacer()
                        if candidate == nil {Button("Undo invalid entry"){clearFields()}}
                    }
                }.frame(width:440)
            }.frame(height:412)
            Divider()
            HStack(spacing:12) {
                Picker("Color",selection:$draft.part) {
                    ForEach(ColorPart.allCases,id:\.self){Text($0.rawValue).tag($0)}
                }.frame(width:153)
                Picker("Bar text",selection:$draft.contrast) {
                    ForEach(BarContrast.allCases,id:\.self){Text($0.rawValue).tag($0)}
                }.frame(width:173)
                Spacer()
                Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Button("Apply"){meter.ink=draft;dismiss()}.disabled(candidate==nil).keyboardShortcut(.defaultAction)
            }
        }.padding(21).fixedSize()
    }
    private var sidebar:some View {
        VStack(spacing:2) {
            ForEach(Metric.allCases) { m in
                let r=draft[m]
                Button {
                    clearFields();metric=m
                } label:{
                    HStack(spacing:7) {
                        Image(systemName:m.icon).frame(width:18).foregroundStyle(m == metric ? Color.accentColor : .secondary)
                        Text(m.rawValue).fontWeight(m == metric ? .semibold:.regular)
                        Spacer(minLength:2)
                        if r.mode == .mono {
                            Image(systemName:"circle.lefthalf.filled").font(.caption).foregroundStyle(.secondary)
                        } else {
                            HStack(spacing:3) {
                                ForEach(0..<(r.mode == .fixed ? 1:3),id:\.self) { i in
                                    Circle().fill(r.colors[i].color).frame(width:9,height:9)
                                        .overlay(Circle().stroke(Color.primary.opacity(0.14),lineWidth:0.6))
                                }
                            }
                        }
                    }.padding(.horizontal,9).frame(height:32)
                        .background(Color.accentColor.opacity(m == metric ? 0.16:0),in:RoundedRectangle(cornerRadius:8))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(candidate==nil).accessibilityLabel(m.rawValue+" · "+r.mode.rawValue)
                    .accessibilityAddTraits(m == metric ? .isSelected:[])
            }
        }.frame(width:208)
    }
    private var preview:some View {
        let light=draft.contrast != .dark
        let base=light ? Color.white:Color.black
        let color=rule.tint(metric,level,light:light)?.color ?? base
        return HStack(spacing:12) {
            VStack(alignment:.leading,spacing:6) {
                Text(metric.rawValue).font(.headline)
                Label(hint,systemImage:band?.icon ?? "circle").font(.callout).foregroundStyle(base.opacity(0.8))
            }
            Spacer()
            Text(meter.text(metric,compact:false)).font(.title2.bold()).monospacedDigit().foregroundStyle(draft.part == .graph ? base:color)
            Trend(samples:meter.series(metric,limit:24),color:draft.part == .number ? base:color,
                  label:metric.rawValue+" chart",summary:meter.trend(metric)).frame(width:77,height:26)
        }.foregroundStyle(base).padding(.horizontal,17).frame(height:75)
            .background(light ? Color(red:0.11,green:0.14,blue:0.19):Color(white:0.91),in:RoundedRectangle(cornerRadius:13))
    }
    private var palette:some View {
        Menu("Palette") {
            Button("Green, yellow, red"){applyPalette(StatRule.traffic)}
            Button("Blue, gold, coral"){applyPalette([RGB(0x73C4FF),RGB(0xFFDB65),RGB(0xFF8E79)])}
            Button("Yellow, amber, red"){applyPalette([RGB(0xFFF2B8),RGB(0xFFAE64),RGB(0xFF878B)])}
            if metric.percent && !metric.lowIsWorse && !pressure {
                Button("Red to violet"){applyPalette([RGB(0xFFDC62),RGB(0xFFAE64),RGB(0xFF878B)],violet:true)}
            }
        }.frame(width:114).disabled(candidate==nil)
    }
    private func applyPalette(_ colors:[RGB],violet:Bool=false) {
        var r=rule
        if !r.mode.bands {r.mode=metric.standard.mode.bands ? metric.standard.mode:.current}
        r.colors=colors;r.violetPeak=violet
        replace(r)
    }
    private func row(_ b:Band)->some View {
        let i=b.rawValue
        let fixed=rule.mode == .fixed
        let label=fixed ? "Fixed" : b.name
        let target=metric
        let color=Binding<Color>(get:{draft[target].colors[i].color},set:{c in
            if let rgb=RGB(c) {draft[target].colors[i]=rgb}
        })
        return HStack(spacing:9) {
            Image(systemName:fixed ? "paintpalette":b.icon).foregroundStyle(.secondary).frame(width:17)
            Text(label).fontWeight(.medium).frame(width:65,alignment:.leading)
            ColorPicker(label+" color",selection:color,supportsOpacity:false).labelsHidden().accessibilityLabel(target.rawValue+" "+label+" color")
            Text(rule.colors[i].label).font(.system(size:12,design:.monospaced)).foregroundStyle(.secondary).textSelection(.enabled)
            Spacer()
            if fixed {Text("Always").foregroundStyle(.secondary)}
            else if pressure {Text("macOS · "+b.name).foregroundStyle(.secondary)}
            else if metric == .heat {
                if b == .normal {Text(rule.warning==1 ? "Nominal":"Nominal or fair").foregroundStyle(.secondary)}
                else {
                    let warning=b == .warning
                    Picker(label,selection:warning ? $draft[metric].warning:$draft[metric].critical) {
                        ForEach(warning ? [1,2]:[2,3],id:\.self){n in
                            Text(["","Fair","Serious","Critical"][n]).tag(Double(n))
                        }
                    }.labelsHidden().frame(width:133).accessibilityLabel(label+" starts at")
                }
            } else if b == .normal {
                Text((metric.lowIsWorse ? "> ":"< ")+number(rule.warning)+" "+metric.unit).foregroundStyle(.secondary)
            } else {
                Text(metric.lowIsWorse ? "≤":"≥").foregroundStyle(.secondary)
                TextField(label,text:threshold(b == .warning)).multilineTextAlignment(.trailing).frame(width:72)
                    .accessibilityLabel(label+" limit in "+metric.unit)
                Text(metric.unit).font(.callout).frame(width:50,alignment:.leading)
            }
        }.frame(height:48)
    }
}
