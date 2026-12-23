import AppKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1,2] {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(pixels)/1024, y: CGFloat(pixels)/1024)
        let tile = NSBezierPath(roundedRect: NSRect(x: 94,y:94,width:836,height:836), xRadius:193, yRadius:193)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = .black.withAlphaComponent(0.34)
        shadow.shadowOffset = NSSize(width: 0,height:-12)
        shadow.shadowBlurRadius = 18
        shadow.set()
        NSColor.black.setFill()
        tile.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: NSColor(srgbRed:0.18,green:0.66,blue:0.97,alpha:1),
                   ending: NSColor(srgbRed:0.13,green:0.16,blue:0.60,alpha:1))!.draw(in:tile,angle:-80)
        NSColor.white.withAlphaComponent(0.3).setStroke()
        tile.lineWidth = 6
        tile.stroke()
        for i in 0...1 {
            let x = CGFloat(273+i*135)
            let arrow = NSBezierPath()
            arrow.lineWidth = 76
            arrow.lineJoinStyle = .round
            arrow.lineCapStyle = .round
            arrow.move(to:.init(x:x,y:364))
            arrow.line(to:.init(x:x+148,y:512))
            arrow.line(to:.init(x:x,y:660))
            NSColor.white.withAlphaComponent(i == 0 ? 0.44 : 1).setStroke()
            arrow.stroke()
        }
        NSColor.white.setFill()
        NSBezierPath(roundedRect:NSRect(x:690,y:271,width:78,height:482), xRadius:39, yRadius:39).fill()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:directory.appendingPathComponent(name))
    }
}
