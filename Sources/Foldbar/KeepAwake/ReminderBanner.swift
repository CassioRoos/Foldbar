import AppKit
import SwiftUI

private struct ReminderCard:View {
    let message:String
    let deadline:Date?
    let extend:()->Void
    let dismiss:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(alignment:.center,spacing:11) {
                Image(systemName:"cup.and.saucer.fill")
                    .font(.system(size:21,weight:.medium)).foregroundStyle(Color.mint)
                    .frame(width:40,height:40)
                    .background(Color.mint.opacity(0.13),in:RoundedRectangle(cornerRadius:12))
                VStack(alignment:.leading,spacing:4) {
                    Text(deadline == nil ? "Foldbar · Preview":"Foldbar · Reminder")
                        .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.72))
                    Text(message).font(.system(size:14,weight:.semibold)).lineLimit(2)
                        .fixedSize(horizontal:false,vertical:true)
                }
                Spacer(minLength:0)
                Button(action:dismiss) {
                    Image(systemName:"xmark.circle.fill").font(.title3).foregroundStyle(.white.opacity(0.65))
                }.buttonStyle(.plain).accessibilityLabel("Dismiss reminder")
            }
            if let deadline {
                HStack {
                    Text("Ends "+deadline.formatted(date:.omitted,time:.standard)).monospacedDigit()
                        .font(.callout).foregroundStyle(.white.opacity(0.8))
                    Spacer()
                    Button("Add 15 min",action:extend).buttonStyle(.borderedProminent)
                        .help("Extend this session by 15 minutes")
                }
            } else {
                Text("A real reminder lets you add 15 minutes.").font(.callout).foregroundStyle(.white.opacity(0.8))
            }
        }.padding(16).frame(width:350)
            .foregroundStyle(.white)
            .background(Color(red:0.075,green:0.106,blue:0.155).opacity(0.98),in:RoundedRectangle(cornerRadius:19))
            .overlay(RoundedRectangle(cornerRadius:19).strokeBorder(.white.opacity(0.16)))
            .environment(\.colorScheme,.dark)
    }
}

@MainActor final class ReminderBanner {
    private var panel:NSPanel?
    private var pending:DispatchWorkItem?
    private var generation=0
    private var preview=false
    var isVisible:Bool {panel?.isVisible == true}
    static func canExtend(captured:Date?,current:Date?,now:Date)->Bool {
        guard let captured,captured == current else {return false}
        return captured > now
    }
    func dismiss() {
        generation += 1
        pending?.cancel()
        pending=nil
        panel?.orderOut(nil)
        panel=nil
    }
    func present(message:String,engine:Engine,preview:Bool=false) {
        if preview && isVisible && !self.preview {return}
        let deadline=preview ? nil:engine.deadline
        guard preview || (engine.active && Self.canExtend(captured:deadline,current:engine.deadline,now:Date())) else {return}
        guard let screen=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main else {return}
        dismiss()
        self.preview=preview
        let ticket=generation
        let close={ [weak self] in
            guard let self,ticket==self.generation else {return}
            self.dismiss()
        }
        let content=NSHostingView(rootView:ReminderCard(message:message,deadline:deadline,extend:{ [weak self,weak engine] in
            guard let self,self.generation==ticket,let engine else {return}
            close()
            if Self.canExtend(captured:deadline,current:engine.deadline,now:Date()) {engine.extendSession()}
        },dismiss:close))
        let available=screen.visibleFrame
        let size=content.fittingSize
        let origin=CGPoint(x:max(available.minX,available.maxX-size.width-16),y:max(available.minY,available.maxY-size.height-14))
        let window=NSPanel(contentRect:NSRect(origin:origin,size:size),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        window.title=preview ? "Foldbar reminder preview":"Foldbar Keep Awake reminder"
        window.backgroundColor = .clear
        window.isOpaque=false
        window.hasShadow=true
        window.hidesOnDeactivate=false
        window.level = .statusBar
        window.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        window.isReleasedWhenClosed=false
        window.contentView=content
        panel=window
        window.orderFrontRegardless()
        let timeout=DispatchWorkItem {close()}
        pending=timeout
        DispatchQueue.main.asyncAfter(deadline:.now()+(preview ? 6:15),execute:timeout)
    }
}
