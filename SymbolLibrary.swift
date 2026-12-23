import SwiftUI

struct SymbolLibrary:View {
    @ObservedObject var engine:Engine
    let edit:(String)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var search=""
    @State private var result=""
    @State private var matched:String?
    private var symbols:[SymbolModel] {
        engine.layout.symbols.filter{search.isEmpty || ($0.name+" "+$0.target.title).localizedCaseInsensitiveContains(search)}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                VStack(alignment:.leading,spacing:4) {
                    Text("Symbol library").font(.title2.bold())
                    Text(engine.selectedProfileName+" · "+String(engine.layout.symbols.count)+" symbols").foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                TextField("Search symbols or actions",text:$search).textFieldStyle(.roundedBorder).frame(width:208)
            }
            ScrollView {
                if symbols.isEmpty {Text("No matching symbols").foregroundStyle(.secondary).padding()}
                ForEach(symbols){ item in
                    Button {edit(item.id);dismiss()} label:{
                        HStack(spacing:12) {
                            StrokeView(points:item.points,fit:true,width:2.5,color:.blue).frame(width:32,height:32)
                            VStack(alignment:.leading,spacing:3) {
                                Text(item.name).fontWeight(.medium).lineLimit(1)
                                Text(item.hint).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.target.title).lineLimit(1).foregroundStyle(.secondary)
                            Image(systemName:"chevron.right").foregroundStyle(.secondary)
                        }.padding(.horizontal,12).frame(height:50).contentShape(Rectangle())
                            .background(Color.accentColor.opacity(item.id==matched ? 0.14:0.045),in:RoundedRectangle(cornerRadius:10))
                    }.buttonStyle(.plain).help("Edit "+item.name+" on the map")
                }
            }.frame(height:224)
            Divider()
            HStack {
                Text("Drawing test").font(.headline)
                Spacer()
                Text("Actions stay off here, even in Live mode.").font(.callout).foregroundStyle(.secondary)
            }
            DrawArea(practice:true){ line in
                let symbol=engine.layout.match(line)
                matched=symbol?.id
                result=symbol.map{$0.name+" → "+$0.target.title} ?? "No match. Try a larger stroke."
            }.frame(height:148)
            HStack {
                Text(result.isEmpty ? "Choose a row to edit it on the map." : result).lineLimit(1).fontWeight(.medium)
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width:583)
    }
}
