import Cocoa

// Generate a refined hardware-utility app icon (anodized graphite squircle + minimal iPhone silhouette & circuit pulse)
// Zero emojis; crisp vector rendering across 16..1024px.

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
let fm = FileManager.default
try? fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func renderIcon(px: Int, to path: String) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let s = CGFloat(px)
    let scale = s / 1024.0
    ctx.cgContext.scaleBy(x: scale, y: scale)

    // macOS rounded squircle enclosure with anodized dark titanium gradient
    let inset: CGFloat = 92
    let rect = NSRect(x: inset, y: inset, width: 1024 - inset * 2, height: 1024 - inset * 2)
    let squircle = NSBezierPath(roundedRect: rect, xRadius: 186, yRadius: 186)

    NSGraphicsContext.saveGraphicsState()
    squircle.addClip()
    let bgGrad = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.20, alpha: 1.0),
        NSColor(calibratedRed: 0.22, green: 0.25, blue: 0.30, alpha: 1.0),
        NSColor(calibratedRed: 0.10, green: 0.12, blue: 0.15, alpha: 1.0),
    ])!
    bgGrad.draw(in: rect, angle: -90)

    // Subtle radial steel sheen
    let sheen = NSGradient(colors: [
        NSColor(calibratedRed: 0.42, green: 0.56, blue: 0.72, alpha: 0.24),
        NSColor(calibratedRed: 0.42, green: 0.56, blue: 0.72, alpha: 0.0),
    ])!
    sheen.draw(fromCenter: NSPoint(x: 512, y: 780), radius: 20, toCenter: NSPoint(x: 512, y: 512), radius: 460, options: [])

    // Subtle hairline grid lines (precision engineering feel)
    NSColor(calibratedWhite: 1.0, alpha: 0.045).setStroke()
    let grid = NSBezierPath()
    grid.lineWidth = 2
    for v in stride(from: 200, through: 824, by: 78) {
        grid.move(to: NSPoint(x: CGFloat(v), y: inset))
        grid.line(to: NSPoint(x: CGFloat(v), y: 1024 - inset))
        grid.move(to: NSPoint(x: inset, y: CGFloat(v)))
        grid.line(to: NSPoint(x: 1024 - inset, y: CGFloat(v)))
    }
    grid.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // Crisp outer rim highlight
    NSColor(calibratedWhite: 1.0, alpha: 0.16).setStroke()
    squircle.lineWidth = 10
    squircle.stroke()

    // Minimalist iPhone 7 chassis outline
    let phoneRect = NSRect(x: 344, y: 196, width: 336, height: 632)
    let phonePath = NSBezierPath(roundedRect: phoneRect, xRadius: 56, yRadius: 56)
    NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.13, alpha: 0.92).setFill()
    phonePath.fill()
    NSColor(calibratedWhite: 0.88, alpha: 0.90).setStroke()
    phonePath.lineWidth = 18
    phonePath.stroke()

    // Inner screen bezel
    let screenRect = NSRect(x: 378, y: 312, width: 268, height: 424)
    let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 16, yRadius: 16)
    let screenGrad = NSGradient(colors: [
        NSColor(calibratedRed: 0.12, green: 0.21, blue: 0.30, alpha: 1.0),
        NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.18, alpha: 1.0),
    ])!
    screenGrad.draw(in: screenPath, angle: -90)
    NSColor(calibratedWhite: 1.0, alpha: 0.25).setStroke()
    screenPath.lineWidth = 5
    screenPath.stroke()

    // Earpiece slit
    let ear = NSBezierPath(roundedRect: NSRect(x: 472, y: 774, width: 80, height: 12), xRadius: 6, yRadius: 6)
    NSColor(calibratedWhite: 0.72, alpha: 0.85).setFill()
    ear.fill()

    // Tactile Home / Touch ID ring (signature iPhone 7 detail)
    let homeRing = NSBezierPath(ovalIn: NSRect(x: 470, y: 222, width: 84, height: 84))
    NSColor(calibratedRed: 0.45, green: 0.68, blue: 0.92, alpha: 0.95).setStroke()
    homeRing.lineWidth = 10
    homeRing.stroke()

    // Clean hardware pulse trace inside the screen
    let trace = NSBezierPath()
    trace.lineWidth = 22
    trace.lineCapStyle = .round
    trace.lineJoinStyle = .round
    trace.move(to: NSPoint(x: 416, y: 524))
    trace.line(to: NSPoint(x: 462, y: 524))
    trace.line(to: NSPoint(x: 492, y: 598))
    trace.line(to: NSPoint(x: 530, y: 446))
    trace.line(to: NSPoint(x: 562, y: 524))
    trace.line(to: NSPoint(x: 608, y: 524))
    NSColor(calibratedRed: 0.42, green: 0.74, blue: 0.98, alpha: 0.98).setStroke()
    trace.stroke()

    // Subtle node dots
    NSColor(calibratedWhite: 0.96, alpha: 0.95).setFill()
    NSBezierPath(ovalIn: NSRect(x: 404, y: 512, width: 24, height: 24)).fill()
    NSBezierPath(ovalIn: NSRect(x: 596, y: 512, width: 24, height: 24)).fill()

    NSGraphicsContext.restoreGraphicsState()

    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: path))
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (name, px) in sizes {
    renderIcon(px: px, to: (outDir as NSString).appendingPathComponent(name))
}
print("Generated \(sizes.count) icon PNGs in \(outDir)")
