import CoreGraphics
import Foundation

// Decisions about folding live here so they can be tested without a status item.
enum FoldState {
    // MARK: Placement

    enum Placement: Equatable {
        case ready
        case notReady   // macOS has not placed the items yet
        case lost       // The arrow is not on any menu bar
        case reversed   // The divider is not left of the arrow

        var issue: String? { issue(otherCopy: false) }
        // A second copy that is folded pushes this one off the screen.
        func issue(otherCopy: Bool) -> String? {
            switch self {
            case .ready, .notReady: nil
            case .lost where otherCopy: "Another copy of Foldbar is running and hides this one. Quit the other copy first."
            case .lost: "Foldbar’s arrow isn’t visible. Close another menu bar app or make room, then try again."
            case .reversed: "Hold left ⌘ and drag the divider to the left of the arrow."
            }
        }
    }

    // An auto-hidden menu bar slides just above the screen. It still belongs to that screen.
    static func screen(for frame: CGRect, in screens: [CGRect]) -> CGRect? {
        screens.filter {
            frame.maxX > $0.minX && frame.maxX <= $0.maxX + 1 &&
            abs(frame.midY - $0.maxY) <= max(80, frame.height * 2)
        }.min { abs(frame.midY - $0.maxY) < abs(frame.midY - $1.maxY) }
    }

    static func placement(arrow: CGRect?, divider: CGRect?, screens: [CGRect]) -> Placement {
        guard let arrow, let divider, !arrow.isEmpty, !divider.isEmpty, !screens.isEmpty else { return .notReady }
        guard screen(for: arrow, in: screens) != nil else { return .lost }
        return divider.midX < arrow.midX ? .ready : .reversed
    }

    // MARK: Spacer widths

    struct Widths: Equatable {
        var divider: CGFloat
        var spacers: [CGFloat] = []
    }

    // Through macOS 26, one very wide divider pushes icons off the screen.
    // macOS 27 drops any item that reaches half the display, so share the width between
    // several narrower items. This path follows reports from similar apps. It still needs
    // testing on macOS 27 hardware.
    static let spacerCount = 4
    static func widths(screens: [CGFloat], sharesWidth: Bool) -> Widths {
        let widest = screens.max() ?? 5000
        guard sharesWidth else { return Widths(divider: max(10000, widest * 2 + 100)) }
        let unit = max(100, ((screens.min() ?? 1200) * 0.45).rounded(.down))
        let needed = min(spacerCount, max(0, Int((widest / unit).rounded(.up)) - 1))
        return Widths(divider: unit, spacers: Array(repeating: unit, count: needed))
    }

    // MARK: Pointer

    enum Action: Equatable { case reveal, fold }

    struct Pointer {
        static let dwell: TimeInterval = 0.36
        static let previewDelay = 5
        private(set) var previewing = false
        private var hoverStart: TimeInterval?
        private var awaySince: TimeInterval?
        private var mustLeave = false

        // Call after every change of state. Folding under the pointer must not reopen at once.
        mutating func reset(previewing: Bool = false, mustLeave: Bool = false) {
            self = Pointer()
            self.previewing = previewing
            self.mustLeave = mustLeave
        }
        // A click during a hover preview keeps the icons open.
        mutating func pin() -> Bool {
            guard previewing else { return false }
            reset()
            return true
        }
        mutating func restartCountdown() { awaySince = nil }
        mutating func postpone(now: TimeInterval, by seconds: TimeInterval, delay: Int) {
            awaySince = now - Double(wait(delay)) + seconds
        }
        private func wait(_ delay: Int) -> Int { delay > 0 ? delay : Self.previewDelay }

        mutating func step(now: TimeInterval, folded: Bool, overArrow: Bool, overBar: Bool, busy: Bool, delay: Int) -> Action? {
            if folded {
                guard overArrow else { hoverStart = nil; mustLeave = false; return nil }
                if busy || mustLeave { hoverStart = nil; return nil }
                guard let start = hoverStart else { hoverStart = now; return nil }
                return now - start > Self.dwell ? .reveal : nil
            }
            guard delay > 0 || previewing, !busy, !overBar else { awaySince = nil; return nil }
            guard let start = awaySince else { awaySince = now; return nil }
            return now - start >= Double(wait(delay)) ? .fold : nil
        }
    }

    // MARK: Open menus

    struct Window: Equatable {
        var id: Int
        var layer: Int
        var frame: CGRect   // Global coordinates with the origin at the top left
    }

    // A menu or popover opened after the reveal hangs just below the menu bar.
    // Menu bar icons are windows too, but they start at the top of the screen. Windows that
    // were already there, such as a permanent overlay, don’t count either.
    // Every display has its own bar height, for example beside a camera cutout.
    struct Bar: Equatable {
        var top: CGFloat
        var height: CGFloat
    }
    static let longestMenu = 120   // Checks, about one a second
    static func menuOpen(_ windows: [Window], since known: Set<Int>, bars: [Bar]) -> Bool {
        windows.contains { window in
            window.layer >= 24 && window.layer < 500 && !known.contains(window.id) &&
            window.frame.height > 40 && window.frame.width > 40 &&
            bars.contains { (($0.height - 6)...($0.height + 24)).contains(window.frame.minY - $0.top) }
        }
    }
}
