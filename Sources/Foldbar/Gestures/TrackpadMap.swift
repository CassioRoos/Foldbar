import SwiftUI
import AppKit

private enum MapItem: Equatable {
    case key(Int), side(Bool), symbol(String)
}

// This view edits the same Layout as the runtime pad. It never dispatches actions.
struct TrackpadMap: View {
    @ObservedObject var engine:Engine
    @Binding var libraryOpen:Bool
    @Environment(\.undoManager) private var undo
    @State private var selected:MapItem = .key(0)
    @State private var adding = false
    @State private var deleting = false
    @State private var focusID:String?
    private var layout:Layout {engine.layout}
    private var currentSymbol:SymbolModel? {
        if case .symbol(let id) = selected {return layout.symbols.first{$0.id==id}}
        return nil
    }
    var body:some View {
        VStack(spacing:10) {
            HStack {
                ProfilePicker(engine:engine)
                Spacer()
                Button("Symbol library & test…",systemImage:"hand.draw"){libraryOpen=true}
            }.frame(height:26)
            diagram.frame(height:316)
            inspector.frame(height:71)
            Divider()
            options
        }
        .onAppear{engine.refreshDevices()}
        .sheet(isPresented:$adding){SymbolSheet(engine:engine)}
        .sheet(isPresented:$libraryOpen) {
            SymbolLibrary(engine:engine){id in
                selected = .symbol(id);focusID = id
            }
        }
        .onChange(of:engine.selectedProfileID){ _,_ in selected = .key(0);focusID=nil}
        .onChange(of:layout.symbols.map(\.id)) { before,after in
            if after.count == before.count+1, after.dropLast().elementsEqual(before), let id = after.last {
                selected = .symbol(id)
                focusID = id
            } else if case .symbol(let id) = selected, !after.contains(id) {selected = .key(0)}
        }
        .alert("Delete this custom symbol?",isPresented:$deleting) {
            Button("Cancel",role:.cancel){}
            Button("Delete",role:.destructive) {
                if let item = currentSymbol, item.base == nil {
                    selected = .key(0)
                    engine.removeSymbol(item.id,undo:undo)
                }
            }
        }
    }

    private var diagram:some View {
        ZoneGrid(layout:layout,key:button,edge:strip) {library}
            .overlay {TouchOverlay(map:engine.tracker.map,layout:layout)}
        .padding(8)
        .background(LinearGradient(colors:[Color(red:0.082,green:0.121,blue:0.19),Color(red:0.037,green:0.061,blue:0.108)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:21))
        .overlay(RoundedRectangle(cornerRadius:21).strokeBorder(.white.opacity(0.13)))
        .foregroundStyle(.white)
    }
    private func button(_ i:Int,_ width:CGFloat)->some View {
        let a = layout.buttons[i]
        let chosen = selected == .key(i)
        return Button {selected = .key(i)} label:{
            VStack(alignment:.leading,spacing:3) {
                HStack(spacing:5) {
                    if let path = a.app {
                        Image(nsImage:NSWorkspace.shared.icon(forFile:path)).resizable().frame(width:14,height:14)
                    } else {
                        Image(systemName:a.icon).font(.system(size:11,weight:.semibold))
                            .foregroundStyle(chosen ? .white : a.empty ? .white.opacity(0.48):.cyan)
                    }
                    Text(Layout.name(i)).font(.system(size:10,weight:.medium)).foregroundStyle(.white.opacity(chosen ? 0.87:0.66))
                }
                Text(a.empty ? "Unassigned" : a.label).font(.system(size:width < 102 ? 11:12,weight:.semibold))
                    .lineLimit(1).minimumScaleFactor(0.83).truncationMode(.middle).foregroundStyle(.white.opacity(!chosen && a.empty ? 0.65:1))
            }.padding(.horizontal,9).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                .background(chosen ? Color.blue:Color.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.white.opacity(chosen ? 0.35:0.06)))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(Layout.name(i)+" · "+a.title)
            .accessibilityLabel(Layout.name(i)+" · "+a.title).accessibilityAddTraits(chosen ? .isSelected : [])
    }
    private func strip(_ left:Bool) ->some View {
        let edge = left ? layout.left : layout.right
        let picked = selected == .side(left)
        let tint:Color = edge.kind == .off ? .gray : edge.kind == .brightness ? .orange : .cyan
        let name = left ? "Left" : "Right"
        return Button {selected = .side(left)} label:{
            VStack(spacing:6) {
                Text(name).font(.system(size:10,weight:.medium)).foregroundStyle(.white.opacity(0.65))
                Spacer(minLength:0)
                Image(systemName:edge.kind.icon).font(.system(size:21,weight:.medium)).foregroundStyle(tint)
                Text(edge.kind.rawValue).font(.system(size:11,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                if edge.kind != .off {
                    Text(edge.kind == .scroll ? (edge.inverted ? "Reversed" : "Vertical") : (edge.inverted ? "↓ raises" : "↑ raises")).font(.system(size:10)).foregroundStyle(tint)
                }
                Spacer(minLength:0)
                Text(edge.kind == .off ? "Assign":String(format:"%.2f×",edge.gain)).font(.system(size:10,weight:.medium)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.72))
            }.padding(.vertical,12).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(tint.opacity(picked ? 0.25:0.11),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(tint.opacity(picked ? 1:0.17),lineWidth:picked ? 2:1))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(name+" edge · "+edge.kind.rawValue)
            .accessibilityAddTraits(picked ? .isSelected : [])
    }
    private var library:some View {
        GeometryReader { area in
            let count = min(5,max(3,Int((area.size.width-12)/86)))
            let columns = Array(repeating:GridItem(.flexible(minimum:0),spacing:5),count:count)
            let compact = layout.symbols.count > count || area.size.height < 165
            let tileHeight:CGFloat = compact ? 68 : 102
            let headingHeight:CGFloat = 34
            VStack(spacing:0) {
                HStack {
                    Text("Center symbols").font(.system(size:12,weight:.semibold))
                    Text("\(layout.symbols.count)").font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    Button {adding=true} label:{
                        Label("Add symbol",systemImage:"plus").font(.system(size:11,weight:.medium)).foregroundStyle(.cyan)
                    }.buttonStyle(.plain)
                }.padding(.horizontal,12).frame(height:headingHeight)
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        LazyVGrid(columns:columns,spacing:5) {
                            ForEach(layout.symbols) { s in
                                symbol(s,compact:compact).frame(height:tileHeight).id(s.id)
                            }
                        }.padding(.horizontal,7).padding(.vertical,4)
                        .frame(minHeight:max(0,area.size.height-headingHeight-3),alignment:.center)
                    }
                    .onChange(of:focusID) { _,id in
                        if let id {proxy.scrollTo(id,anchor:.center)}
                    }
                }
            }
        }.background(Color.white.opacity(0.035),in:RoundedRectangle(cornerRadius:12))
        .clipShape(RoundedRectangle(cornerRadius:12))
    }
    private func symbol(_ s:SymbolModel, compact:Bool)->some View {
        let picked = selected == .symbol(s.id)
        let target = s.target
        return Button {selected = .symbol(s.id)} label:{
            VStack(spacing:compact ? 3:7) {
                StrokeView(points:s.points,fit:true,width:compact ? 2:2.6,color:picked ? .white:.cyan)
                    .frame(width:compact ? 24:34,height:compact ? 23:33)
                Text(s.name).font(.system(size:12,weight:.semibold)).lineLimit(1)
                Text(target.empty ? "Unassigned":target.label).lineLimit(1).truncationMode(.middle)
                    .font(.system(size:10,weight:.medium)).foregroundStyle(picked ? Color.white : target.empty ? .white.opacity(0.55):.cyan)
            }.padding(.horizontal,4).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(picked ? Color.blue:Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(.white.opacity(picked ? 0.37:0.05)))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(s.name+" · "+target.title+"\n"+s.hint)
            .accessibilityLabel(s.name+" · "+target.title).accessibilityAddTraits(picked ? .isSelected:[])
    }
    @ViewBuilder private var inspector:some View {
        switch selected {
        case .key(let n):
            assignment(Layout.name(n), layout.buttons[n].action == .capture && layout.buttons[n].app == nil ? "Drag to capture an area. Press Esc to cancel." : layout.buttonHint(n),
                       Binding(get:{layout.buttons[n]},set:{engine.assign($0,to:.button(n),undo:undo)}))
        case .symbol(let id):
            if let s = currentSymbol {
                let target = Binding<Destination>(get:{layout.symbols.first{$0.id == id}?.target ?? Destination()},set:{engine.assign($0,to:.symbol(id),undo:undo)})
                assignment(s.name,s.hint,target,removable:s.base == nil)
            }
        case .side(let left):
            EdgeEditor(name:left ? "Left edge":"Right edge",edge:left ? $engine.layout.left:$engine.layout.right).padding(.horizontal,4)
        }
    }
    private func assignment(_ name:String,_ hint:String,_ binding:Binding<Destination>,removable:Bool=false)->some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:5) {
                Text(name).font(.headline).lineLimit(1)
                Text(hint).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            let target = binding.wrappedValue
            if target.app != nil || [.capture,.chat,.chatWeb,.claude,.notes].contains(target.action) {
                Button("Try"){engine.launch(target)}.disabled(engine.practice)
                    .help(engine.practice ? "Switch to Live to try this assignment." : "Run " + target.title)
            }
            Assignment(name:name,target:binding)
            Button("Clear"){binding.wrappedValue = Destination()}.disabled(binding.wrappedValue.empty)
            if removable {
                Button {deleting=true} label:{Image(systemName:"trash")}.help("Delete custom symbol").accessibilityLabel("Delete custom symbol")
            }
        }.padding(.horizontal,4)
    }
    @ViewBuilder private var holdControls:some View {
        Toggle("Hold",isOn:$engine.hold).toggleStyle(.switch).fixedSize()
        Picker("Activation key",selection:$engine.layout.trigger) {
            ForEach(Layout.triggers,id:\.self){Text($0).tag($0)}
        }.labelsHidden().frame(width:102).disabled(!engine.hold)
    }
    @ViewBuilder private var delayControls:some View {
        Text("Delay")
        Slider(value:$engine.layout.delay,in:0.15...0.8,step:0.05).disabled(!engine.hold).frame(width:103).accessibilityLabel("Hold delay")
        Text(String(format:"%.2f s",engine.layout.delay)).monospacedDigit()
    }
    private var zoneSwitch:some View {
        Toggle("Physical zones",isOn:$engine.layout.physical).toggleStyle(.switch).fixedSize()
    }
    private var options:some View {
        VStack(spacing:12) {
            // A narrow window moves the delay to its own row.
            ViewThatFits(in:.horizontal) {
                HStack(spacing:10) {holdControls;Spacer();delayControls;Spacer();zoneSwitch}
                VStack(spacing:12) {
                    HStack(spacing:10) {holdControls;Spacer();zoneSwitch}
                    HStack(spacing:10) {delayControls;Spacer()}
                }
            }
            HStack(spacing:10) {
                Text("Row height")
                Slider(value:$engine.layout.band,in:0.16...0.26,step:0.01).accessibilityLabel("Row height")
                Text("\(Int(round(engine.layout.band*100)))%").monospacedDigit()
                Spacer().frame(width:25)
                Text("Side width")
                Slider(value:$engine.layout.rail,in:0.10...0.22,step:0.01).accessibilityLabel("Side width")
                Text("\(Int(round(engine.layout.rail*100)))%").monospacedDigit()
            }
        }.padding(14).background(Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:14))
    }
}
