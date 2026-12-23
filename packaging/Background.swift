import AppKit

// Finder places the draggable items at (150, 154) and (470, 154) from the top left.
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let bounds = NSRect(x: 0, y: 0, width: 620, height: 330)
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 620 * scale, pixelsHigh: 330 * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    let sky = NSColor(srgbRed: 0.87, green: 0.93, blue: 1, alpha: 1)
    let ink = NSColor(srgbRed: 0.08, green: 0.15, blue: 0.29, alpha: 1)
    NSGradient(starting: sky, ending: .white)!.draw(in: bounds, angle: 90)

    func centered(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight) {
        let line = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: ink
        ])
        line.draw(at: NSPoint(x: round((bounds.width - line.size().width) / 2), y: y))
    }
    centered("Drag Foldbar to Applications", y: 263, size: 24, weight: .bold)
    for i in 0...1 {
        let x = CGFloat(288 + i * 24)
        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: x, y: 158))
        arrow.line(to: NSPoint(x: x + 18, y: 176))
        arrow.line(to: NSPoint(x: x, y: 194))
        arrow.lineCapStyle = .round
        arrow.lineJoinStyle = .round
        arrow.lineWidth = 8
        NSColor(srgbRed: 0.15, green: 0.39, blue: 0.92, alpha: i == 0 ? 0.4 : 1).setStroke()
        arrow.stroke()
    }
    centered("Then open Foldbar from Applications and look near the clock.", y: 51, size: 15, weight: .medium)
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "background.png" : "background@2x.png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
}
