import CoreGraphics
import Foundation

@main enum FoldTests {
    static func main() {
        var count = 0
        func check(_ condition: Bool, _ label: String) {
            precondition(condition, label)
            count += 1
        }

        // Placement on one display, an auto-hidden bar, a second display and a lost arrow.
        let screen = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        let left = CGRect(x: -1920, y: 100, width: 1920, height: 1080)
        func item(_ x: CGFloat, _ y: CGFloat = 1084) -> CGRect { CGRect(x: x, y: y, width: 31, height: 33) }
        func place(_ arrow: CGRect?, _ divider: CGRect?, _ screens: [CGRect] = [screen]) -> FoldState.Placement {
            FoldState.placement(arrow: arrow, divider: divider, screens: screens)
        }
        check(place(item(1300), item(1260)) == .ready, "Normal order")
        check(place(item(1300, 1117), item(1260, 1117)) == .ready, "Auto-hidden bar sits above the screen")
        check(place(item(1260), item(1300)) == .reversed, "Divider on the wrong side")
        check(place(item(1300, 400), item(1260, 400)) == .lost, "Arrow away from any menu bar")
        check(place(item(-5000), item(-5040)) == .lost, "Arrow pushed off the screen")
        check(place(item(-200, 1150), item(-240, 1150), [screen, left]) == .ready, "Second display with a negative origin")
        check(place(nil, item(1)) == .notReady && place(.zero, item(1)) == .notReady && place(item(2), item(1), []) == .notReady, "Not laid out yet")
        check(FoldState.Placement.ready.issue == nil && FoldState.Placement.notReady.issue == nil, "No false warnings")
        check(FoldState.Placement.lost.issue != nil && FoldState.Placement.reversed.issue != nil, "Problems are explained")
        check(FoldState.Placement.lost.issue(otherCopy: true) != FoldState.Placement.lost.issue && FoldState.Placement.ready.issue(otherCopy: true) == nil, "A second copy is named only when it matters")

        // Spacer widths.
        check(FoldState.widths(screens: [1728], sharesWidth: false) == .init(divider: 10000), "Wide divider on macOS 26")
        check(FoldState.widths(screens: [6016], sharesWidth: false).divider == 12132, "Wider than a very wide display")
        for screens in [[1512.0], [1728], [1512, 3840], [1470, 5120], [1920, 1080]] as [[CGFloat]] {
            let widths = FoldState.widths(screens: screens, sharesWidth: true)
            let all = [widths.divider] + widths.spacers
            check(all.allSatisfy { $0 < screens.min()! / 2 }, "Every item stays below half the narrowest display")
            check(widths.spacers.count <= FoldState.spacerCount, "Bounded number of items")
            check(all.reduce(0, +) >= min(screens.max()!, all[0] * CGFloat(FoldState.spacerCount + 1)), "Covers the widest display when possible")
        }

        // Hover, click to keep open, then hide.
        var pointer = FoldState.Pointer()
        func step(_ now: Double, folded: Bool, arrow: Bool = false, bar: Bool = false, busy: Bool = false, delay: Int = 0) -> FoldState.Action? {
            pointer.step(now: now, folded: folded, overArrow: arrow, overBar: bar, busy: busy, delay: delay)
        }
        check(step(0, folded: true, arrow: true) == nil, "Hover starts")
        check(step(0.3, folded: true, arrow: true) == nil, "Too short")
        check(step(0.4, folded: true, arrow: true) == .reveal, "Hover reveals")
        pointer.reset(previewing: true)
        check(pointer.pin(), "A click during a preview keeps the icons open")
        check(!pointer.pin(), "The next click is an ordinary toggle")
        check(step(1, folded: false) == nil && step(100, folded: false) == nil, "A pinned group stays open in Manual mode")
        pointer.reset(previewing: true)
        check(step(200, folded: false, bar: true) == nil && step(201, folded: false) == nil, "Countdown starts after leaving the bar")
        check(step(205.9, folded: false) == nil && step(206, folded: false) == .fold, "A preview closes after five seconds")
        pointer.reset()
        check(step(0, folded: false, delay: 3) == nil && step(3, folded: false, delay: 3) == .fold, "Chosen delay")
        check(step(3.1, folded: false, busy: true, delay: 3) == nil && step(4, folded: false, delay: 3) == nil, "Busy restarts the countdown")
        pointer.reset()
        check(step(0, folded: false, delay: 10) == nil, "Countdown")
        pointer.postpone(now: 10, by: 1, delay: 10)
        check(step(10.5, folded: false, delay: 10) == nil && step(11, folded: false, delay: 10) == .fold, "An open menu postpones hiding")
        pointer.reset(mustLeave: true)
        check(step(0, folded: true, arrow: true) == nil && step(5, folded: true, arrow: true) == nil, "Folding under the pointer doesn’t reopen")
        check(step(6, folded: true) == nil && step(7, folded: true, arrow: true) == nil && step(7.5, folded: true, arrow: true) == .reveal, "Leaving re-arms hover")

        // Another app’s menu below the bar.
        func window(_ id: Int, layer: Int = 101, y: CGFloat = 33, width: CGFloat = 240, height: CGFloat = 300) -> FoldState.Window {
            .init(id: id, layer: layer, frame: CGRect(x: 900, y: y, width: width, height: height))
        }
        func open(_ windows: [FoldState.Window], known: Set<Int> = []) -> Bool {
            FoldState.menuOpen(windows, since: known, bars: [.init(top: 0, height: 33), .init(top: -1080, height: 24)])
        }
        check(open([window(1)]) && open([window(1, layer: 25, y: 40)]) && open([window(1, y: -1056)]), "Menus and popovers on either display")
        check(!open([window(1)], known: [1]), "An overlay that was already there")
        check(!open([window(1, layer: 25, y: 0, width: 60, height: 44)]) && !open([window(1, layer: 24, y: 0, width: 1728, height: 44)]), "Newly revealed icons are not menus")
        check(!open([window(1, layer: 0)]) && !open([window(1, y: 500)]) && !open([window(1, height: 33)]) && !open([]), "Ordinary windows and the bar itself")

        // Full readings leave room for the divider and icons. Compact readings may use it.
        check(BarFit.fitsFull(304, available: 423) && !BarFit.fitsFull(417, available: 423), "Room for revealed icons")
        print("Passed \(count) fold, hover, placement, spacer and menu checks")
    }
}
