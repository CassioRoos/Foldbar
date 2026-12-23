import SwiftUI

// Only the current contact is retained. The editor selection and the gesture's
// starting zone stay independent of the zone underneath the moving finger.
@MainActor final class LiveMap: ObservableObject {
    @Published private(set) var listening = false
    @Published var issue:String?
    var reconnect:(()->Void)?
    @Published private(set) var sample = MapSample()
    @Published private(set) var detected = false
    func listen(_ on: Bool) {
        if on == listening { return }
        sample = MapSample()
        detected = false
        listening = on
    }
    func receive(_ contact: Contact) {
        guard listening else { return }
        let next = MapSample(contact)
        if next.point != nil && !detected { detected = true }
        if next != sample { sample = next }
    }
}

struct LiveStatus: View {
    @ObservedObject var map: LiveMap
    let layout: Layout
    private var label: String {
        if !layout.physical {return "Physical zones off"}
        if let issue=map.issue {return issue}
        if !TouchSource.shared.available {return "Trackpad unavailable"}
        if !map.listening {return "Preview paused"}
        if map.sample.multiple {return "Use one finger"}
        guard let p = map.sample.point else {return map.detected ? "Touch detected" : "Ready for touch"}
        switch layout.region(p) {
        case .button(let i):return Layout.name(i)
        case .center:return "Center"
        case .edge(let left):return left ? "Left edge" : "Right edge"
        }
    }
    var body: some View {
        HStack(spacing:6) {
            HStack(spacing:6) {
                Circle().fill(map.listening ? Color.mint : map.issue==nil ? .secondary:.orange).frame(width:7,height:7)
                Text(label).font(.system(size:11,weight:.medium)).lineLimit(1)
            }.padding(.horizontal,10).padding(.vertical,5)
                .background((map.listening ? Color.mint : .secondary).opacity(0.12), in:Capsule())
                .accessibilityElement(children:.combine)
            if layout.physical {
                Button {map.reconnect?()} label: {Image(systemName:"arrow.clockwise")}
                    .help("Reconnect the built-in trackpad. If unavailable, open Gesture Pad.")
                    .accessibilityLabel("Reconnect trackpad")
            }
        }
    }
}

struct TouchOverlay: View {
    @ObservedObject var map: LiveMap
    let layout: Layout
    var body: some View {
        Canvas { ctx,size in
            guard let p = map.sample.point else {return}
            let box = layout.zoneRect(layout.region(p),size:size)
            let outline = Path(roundedRect:box,cornerRadius:12)
            let mint = Color(red:0.26,green:1,blue:0.79)
            ctx.fill(outline,with:.color(mint.opacity(0.15)))
            ctx.stroke(outline,with:.color(mint),lineWidth:2.5)
            let x = p.x*size.width, y = p.y*size.height
            func dot(_ r:CGFloat)->Path {
                Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
            }
            ctx.fill(dot(18),with:.color(mint.opacity(0.22)))
            ctx.fill(dot(11),with:.color(.black.opacity(0.68)))
            ctx.stroke(dot(11),with:.color(mint),lineWidth:2)
            ctx.fill(dot(6),with:.color(.white))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct PracticeNote: View {
    @ObservedObject var trace: Trace
    let hint:String
    var body: some View {
        Text(trace.inMap ? trace.message : hint)
            .font(.callout).foregroundStyle(trace.inMap ? Color.primary : .secondary).lineLimit(1)
    }
}
