import SwiftUI
import AppKit

extension Metric {
    var tint: Color {
        switch self {
        case .cpu,.load: .blue
        case .ram,.pressure,.swap: .purple
        case .gpu,.heat: .orange
        case .battery,.uptime: .green
        case .down,.disk: .teal
        case .up: .indigo
        }
    }
}

struct Trend:View {
    let samples:[Double]
    let color:Color
    // Charts inside a labeled card or button leave this empty and stay hidden from VoiceOver.
    var label=""
    var summary=""
    var body:some View {
        Canvas {ctx,size in
            let h=size.height-3
            var path=Path()
            let gap=size.width/CGFloat(max(samples.count-1,1))
            for (i,n) in samples.enumerated() {
                let p=CGPoint(x:samples.count==1 ? size.width : CGFloat(i)*gap,y:1.5+(1-n)*h)
                if i == 0 {path.move(to:p)} else {path.addLine(to:p)}
            }
            guard let last=samples.last else {return}
            ctx.stroke(path,with:.color(color),style:.init(lineWidth:1.6,lineCap:.round,lineJoin:.round))
            path.addLine(to:CGPoint(x:size.width,y:size.height))
            path.addLine(to:CGPoint(x:samples.count==1 ? size.width:0,y:size.height))
            path.closeSubpath()
            ctx.fill(path,with:.linearGradient(Gradient(colors:[color.opacity(0.28),color.opacity(0.03)]),startPoint:.zero,endPoint:.init(x:0,y:size.height)))
            ctx.fill(Path(ellipseIn:CGRect(x:size.width-3,y:(1-last)*h,width:3,height:3)),with:.color(color))
        }.accessibilityElement().accessibilityLabel(label).accessibilityValue(summary).accessibilityHidden(label.isEmpty)
    }
}

struct Dashboard:View {
    @ObservedObject var meter:Monitor
    @Environment(\.colorScheme) private var scheme
    let configure:()->Void
    let activity:()->Void
    // A popover is placed before its content is measured. Without a size it assumes 320 × 320 points,
    // then grows upward past the top of the screen when the dashboard turns out taller.
    func controller()->NSViewController {
        let host=NSHostingController(rootView:self)
        host.sizingOptions=[.preferredContentSize]
        return host
    }
    var body:some View {
        VStack(spacing:11) {
            HStack {
                Text("System stats").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Circle().fill(.green).frame(width:6,height:6).accessibilityHidden(true)
                Text("Live · every \(meter.period)s").font(.caption).foregroundStyle(.secondary)
            }
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:7) {
                ForEach(Metric.allCases) {m in card(m)}
            }
            HStack {
                Button("Activity Monitor",action:activity)
                Spacer()
                Button("Customize…",action:configure).buttonStyle(.borderedProminent)
            }
        }.padding(14).frame(width:393)
    }
    private func card(_ m:Metric)->some View {
        let tint=meter.tint(m,light:scheme == .dark)
        let alarm=meter.band(m).flatMap{$0 == .normal ? nil:$0}
        let pinned=meter.options.pins.contains(m)
        let detail=m == .ram && meter.options.ramGB ? meter.reading.text(.ram)+" used" : meter.reading.detail(m)
        return VStack(alignment:.leading,spacing:4) {
            HStack(spacing:5) {
                Image(systemName:m.icon).foregroundStyle(m.tint)
                Text(m.rawValue).font(.system(size:11,weight:.medium)).foregroundStyle(.secondary)
                Spacer()
                if let alarm {Image(systemName:alarm.icon).font(.caption)}
                if pinned {Image(systemName:"pin.fill").font(.system(size:9)).foregroundStyle(.tertiary)}
            }
            HStack(spacing:7) {
                Text(meter.text(m,compact:false)).foregroundStyle(meter.ink.part == .graph ? Color.primary : tint ?? .primary).font(.system(size:17,weight:.semibold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength:0)
                Trend(samples:meter.series(m),color:meter.ink.part == .number ? Color.secondary : tint ?? .secondary).frame(width:52,height:18)
            }
            HStack(spacing:0) {
                if let alarm {Text(alarm.name).fontWeight(.semibold).foregroundStyle(.primary);Text(" · ")}
                Text(detail)
            }.font(.system(size:10)).lineLimit(1).foregroundStyle(.secondary)
        }.padding(.horizontal,10).frame(height:71)
            .background(Color.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color.primary.opacity(alarm == nil ? 0:0.35)))
            .help(meter.description(m)+"\n"+m.explanation)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(meter.description(m)+(pinned ? " · pinned":""))
            .accessibilityValue(detail+" · "+meter.trend(m))
    }
}

struct StatsSettings:View {
    @ObservedObject var meter:Monitor
    @Environment(\.colorScheme) private var scheme
    @State private var editingInk=false
    @State private var editingAlerts=false
    @State private var replaced="Bar options replaced."
    private var barHint:String {
        if meter.isSnoozed {return "Stat alerts paused · "+meter.snoozeSummary}
        if !prefs.enabled {return meter.alerts.enabledCount>0 ? "Hidden · Alerts still active." : "Preview · Readings hidden from the bar."}
        switch meter.fit {
        case .full:return "Click the numbers to see all 12 readings."
        case .compact:return "Compact view · Limited space in the bar."
        case .arrow:return "Arrow only · Right-click for the dashboard."
        }
    }
    private var prefs:BarOptions {meter.options}
    private var atLimit:Bool {prefs.pins.count==4}
    var body:some View {
        VStack(alignment:.leading,spacing:13) {
            HStack(spacing:16) {
                VStack(alignment:.leading,spacing:6) {
                    Toggle("Show in menu bar",isOn:$meter.options.enabled).toggleStyle(.switch).font(.headline)
                    Text(barHint).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength:0)
                HStack(spacing:7) {
                    Image(systemName:"chevron.left").font(.system(size:13,weight:.bold))
                    if meter.fit != .arrow || !prefs.enabled {
                        let preview=meter.image(compact:meter.compacted,light:meter.ink.contrast != .dark,preview:true)
                        Image(nsImage:preview).resizable().renderingMode(.original).scaledToFit()
                            .frame(width:min(preview.size.width,380),height:22).accessibilityLabel(meter.summary)
                    }
                }.foregroundStyle(meter.ink.contrast == .dark ? Color.black : .white).padding(.horizontal,11).frame(height:34)
                    .background(meter.ink.contrast == .dark ? Color(white:0.91) : Color(red:0.095,green:0.13,blue:0.19),in:RoundedRectangle(cornerRadius:9))
            }.padding(14).background(Color.primary.opacity(0.048),in:RoundedRectangle(cornerRadius:13))
            HStack(spacing:6) {
                Text("Pinned").font(.headline).frame(width:60,alignment:.leading)
                ForEach(Array(prefs.pins.enumerated()),id:\.element) { i,m in
                    HStack(spacing:4) {
                        Image(systemName:m.icon).foregroundStyle(m.tint)
                        Text(m.tag).font(.system(size:11,weight:.semibold)).accessibilityLabel(m.rawValue)
                        Button {meter.options.pins.swapAt(i,i-1)} label:{Image(systemName:"chevron.left")}
                            .disabled(i==0).help("Move earlier").accessibilityLabel("Move "+m.rawValue+" earlier")
                        Button {meter.options.pins.swapAt(i,i+1)} label:{Image(systemName:"chevron.right")}
                            .disabled(i==prefs.pins.count-1).help("Move later").accessibilityLabel("Move "+m.rawValue+" later")
                    }.buttonStyle(.plain).padding(.horizontal,9).frame(height:28)
                        .background(Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                }
                Spacer()
                Menu("Presets") {
                    Button("Essentials"){preset("Essentials",[.cpu,.ram],.stacked)}
                    Button("Performance"){preset("Performance",[.cpu,.gpu,.ram,.pressure],.stacked)}
                    Button("Network"){preset("Network",[.down,.up],.stacked)}
                    Button("Laptop"){preset("Laptop",[.battery,.heat,.cpu,.ram],.cycle)}
                    Divider()
                    Button("Reset all bar options"){replace(BarOptions(),"Bar options reset · Colors and alerts kept.")}
                }.frame(width:100).help("Presets replace the pinned readings and layout. Reset also restores refresh, units, graphs and labels.")
            }
            VStack(alignment:.leading,spacing:7) {
                HStack {
                    Text("Choose readings").font(.headline)
                    Button {editingInk=true} label:{Label("Colors…",systemImage:"paintpalette")}
                    Button {editingAlerts=true} label:{
                        Label("Alerts…",systemImage:meter.isSnoozed ? "bell.slash.fill" : meter.alerts.enabledCount>0 ? "bell.fill":"bell")
                    }.help("Sustained readings · \(meter.alerts.enabledCount) alerts enabled")
                    Spacer()
                    if meter.undoOptions != nil {
                        Text(replaced).font(.callout).foregroundStyle(.secondary)
                        Button("Undo"){meter.undoReplacement()}
                    } else {
                        Text(atLimit ? "4 of 4 · Unpin one to add another." : "\(prefs.pins.count) of 4 · Click to pin or unpin.").font(.callout).foregroundStyle(.secondary)
                    }
                }
                LazyVGrid(columns:[GridItem(.adaptive(minimum:200),spacing:7)],spacing:7) {
                    ForEach(Metric.allCases) { m in tile(m) }
                }
            }
            controls
        }.sheet(isPresented:$editingInk) {InkEditor(meter:meter)}
            .sheet(isPresented:$editingAlerts) {StatAlertEditor(meter:meter)}
            .task(id:meter.undoOptions) {
                // Leave time to notice the change, then return the row to its usual hint.
                guard meter.undoOptions != nil,(try? await Task.sleep(for:.seconds(20))) != nil else {return}
                meter.forgetReplacement()
            }
    }
    private func replace(_ options:BarOptions,_ message:String) {
        replaced=message
        meter.replaceOptions(options)
    }
    func preset(_ name:String,_ pins:[Metric],_ style:BarStyle) {
        var replacement=prefs
        replacement.pins=pins
        replacement.style=style
        replacement.enabled=true
        replace(replacement,name+" preset applied.")
    }
    private func tile(_ m:Metric)->some View {
        let pinned=prefs.pins.contains(m)
        let tint=meter.tint(m,light:scheme == .dark)
        let alarm=meter.band(m).flatMap{$0 == .normal ? nil:$0}
        return Button {meter.options.toggle(m)} label:{
            HStack(spacing:7) {
                Image(systemName:m.icon).font(.system(size:14,weight:.medium)).foregroundStyle(m.tint).frame(width:19)
                VStack(alignment:.leading,spacing:3) {
                    Text(m.rawValue).font(.system(size:11,weight:.medium)).foregroundStyle(.secondary)
                    Text(meter.text(m,compact:false)).foregroundStyle(meter.ink.part == .graph ? Color.primary : tint ?? .primary).monospacedDigit().fontWeight(.semibold)
                }.lineLimit(1).minimumScaleFactor(0.8)
                if let alarm {Image(systemName:alarm.icon).font(.caption).help(alarm.name)}
                Spacer(minLength:0)
                Trend(samples:meter.series(m),color:meter.ink.part == .number ? Color.secondary : tint ?? .secondary).frame(width:47,height:22)
                Image(systemName:pinned ? "checkmark.circle.fill":"plus.circle")
                    .foregroundStyle(pinned ? Color.blue:Color.secondary.opacity(0.52))
            }.padding(.horizontal,10).frame(height:49)
                .background(pinned ? Color.blue.opacity(0.09):Color.primary.opacity(0.044),in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(pinned ? Color.blue.opacity(0.75):Color.primary.opacity(0.045)))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(pinned ? prefs.pins.count==1:atLimit)
            .help(meter.description(m)+"\n"+m.explanation).accessibilityLabel(meter.description(m)+(pinned ? " · pinned":""))
            .accessibilityValue(meter.trend(m)).accessibilityAddTraits(pinned ? .isSelected:[])
    }
    private var controls:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:12) {
                Picker("Layout",selection:$meter.options.style){
                    ForEach(BarStyle.allCases,id:\.self) {Text($0.rawValue).tag($0)}
                }.pickerStyle(.segmented).frame(width:285)
                if prefs.style == .cycle {
                    Picker("Rotate",selection:$meter.options.rotateEvery){
                        ForEach([5,10,20,30],id:\.self){Text("\($0)s").tag($0)}
                    }.frame(width:112)
                }
                Spacer()
                Picker("Refresh",selection:$meter.options.interval) {
                    ForEach([1,2,5,10,30],id:\.self){Text("\($0)s").tag($0)}
                }.frame(width:129)
            }
            HStack(spacing:21) {
                Toggle("Mini graphs",isOn:$meter.options.graphs)
                Toggle("Icon labels",isOn:$meter.options.icons)
                Toggle("RAM in GiB",isOn:$meter.options.ramGB)
                Toggle("Network in bits/s",isOn:$meter.options.bits)
            }
            Divider()
            HStack {
                Toggle("Slow refresh on battery (5s minimum)",isOn:$meter.options.economical)
                Spacer()
                Text("Updating every \(meter.period)s").font(.callout).foregroundStyle(.secondary)
            }
        }.padding(14).background(Color.primary.opacity(0.042),in:RoundedRectangle(cornerRadius:12))
    }
}
