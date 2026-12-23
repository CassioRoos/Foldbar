import Foundation

enum BarFit:Equatable {
    case full,compact,arrow
    // AppKit anchors the right edge of the status item and expands it left.
    // Account for the window padding separately from NSStatusItem.length.
    static func budget(frame:CGRect,screen:CGRect,rightArea:CGRect?,currentWidth:CGFloat)->CGFloat? {
        guard !frame.isEmpty,!screen.isEmpty,frame.maxX>screen.minX,frame.maxX<=screen.maxX+1 else {return nil}
        let start:CGFloat
        if let area=rightArea,!area.isEmpty {
            start=area.minX
        } else {
            // Leave the app menu some space on a display without a notch.
            start=screen.minX+min(320,screen.width*0.30)
        }
        let padding=min(32,max(0,frame.width-currentWidth))
        return max(0,frame.maxX-start-padding-6)
    }
    static func pick(available:CGFloat,full:CGFloat,compact:CGFloat)->BarFit {
        if full<=available {return .full}
        if compact<=available {return .compact}
        return .arrow
    }
}
