import Cocoa

// Render a 1280x640 GitHub Social Preview / README hero banner (no emojis, refined hardware aesthetic).
let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "social-preview.png"
let W: CGFloat = 1280
let H: CGFloat = 640

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(W),
    pixelsHigh: Int(H),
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

// Base anodized graphite gradient
let bgRect = NSRect(x: 0, y: 0, width: W, height: H)
let bgGrad = NSGradient(colors: [
    NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.14, alpha: 1.0),
    NSColor(calibratedRed: 0.13, green: 0.16, blue: 0.21, alpha: 1.0),
    NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.12, alpha: 1.0),
])!
bgGrad.draw(in: bgRect, angle: -25)

// Subtle radial steel illumination behind the device emblem
let glow = NSGradient(colors: [
    NSColor(calibratedRed: 0.27, green: 0.52, blue: 0.78, alpha: 0.24),
    NSColor(calibratedRed: 0.27, green: 0.52, blue: 0.78, alpha: 0.0),
])!
glow.draw(fromCenter: NSPoint(x: 245, y: 320), radius: 20, toCenter: NSPoint(x: 245, y: 320), radius: 340, options: [])

// Precision engineering hairline grid
NSColor(calibratedWhite: 1.0, alpha: 0.035).setStroke()
let grid = NSBezierPath()
grid.lineWidth = 1
for x in stride(from: 64, through: 1216, by: 64) {
    grid.move(to: NSPoint(x: CGFloat(x), y: 0))
    grid.line(to: NSPoint(x: CGFloat(x), y: H))
}
for y in stride(from: 64, through: 576, by: 64) {
    grid.move(to: NSPoint(x: 0, y: CGFloat(y)))
    grid.line(to: NSPoint(x: W, y: CGFloat(y)))
}
grid.stroke()

// Left hardware icon badge
let badgeRect = NSRect(x: 96, y: 162, width: 296, height: 316)
let badgePath = NSBezierPath(roundedRect: badgeRect, xRadius: 56, yRadius: 56)
let badgeGrad = NSGradient(colors: [
    NSColor(calibratedRed: 0.17, green: 0.20, blue: 0.25, alpha: 0.95),
    NSColor(calibratedRed: 0.11, green: 0.13, blue: 0.16, alpha: 0.95),
])!
badgeGrad.draw(in: badgePath, angle: -90)
NSColor(calibratedWhite: 1.0, alpha: 0.16).setStroke()
badgePath.lineWidth = 2
badgePath.stroke()

// Stylized iPhone 7 chassis inside badge
let phoneRect = NSRect(x: 184, y: 206, width: 120, height: 228)
let phonePath = NSBezierPath(roundedRect: phoneRect, xRadius: 21, yRadius: 21)
NSColor(calibratedRed: 0.07, green: 0.08, blue: 0.10, alpha: 1.0).setFill()
phonePath.fill()
NSColor(calibratedWhite: 0.88, alpha: 0.92).setStroke()
phonePath.lineWidth = 6
phonePath.stroke()

let screenRect = NSRect(x: 196, y: 248, width: 96, height: 150)
let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 6, yRadius: 6)
let screenGrad = NSGradient(colors: [
    NSColor(calibratedRed: 0.13, green: 0.25, blue: 0.37, alpha: 1.0),
    NSColor(calibratedRed: 0.08, green: 0.13, blue: 0.20, alpha: 1.0),
])!
screenGrad.draw(in: screenPath, angle: -90)
NSColor(calibratedWhite: 1.0, alpha: 0.22).setStroke()
screenPath.lineWidth = 1.5
screenPath.stroke()

let ear = NSBezierPath(roundedRect: NSRect(x: 230, y: 413, width: 28, height: 4.5), xRadius: 2.2, yRadius: 2.2)
NSColor(calibratedWhite: 0.72, alpha: 0.85).setFill()
ear.fill()

let homeRing = NSBezierPath(ovalIn: NSRect(x: 229, y: 216, width: 30, height: 30))
NSColor(calibratedRed: 0.45, green: 0.72, blue: 0.96, alpha: 0.95).setStroke()
homeRing.lineWidth = 3.5
homeRing.stroke()

let pulse = NSBezierPath()
pulse.lineWidth = 7.5
pulse.lineCapStyle = .round
pulse.lineJoinStyle = .round
pulse.move(to: NSPoint(x: 208, y: 323))
pulse.line(to: NSPoint(x: 226, y: 323))
pulse.line(to: NSPoint(x: 236, y: 350))
pulse.line(to: NSPoint(x: 250, y: 294))
pulse.line(to: NSPoint(x: 262, y: 323))
pulse.line(to: NSPoint(x: 280, y: 323))
NSColor(calibratedRed: 0.42, green: 0.74, blue: 0.98, alpha: 1.0).setStroke()
pulse.stroke()

NSColor(calibratedWhite: 0.96, alpha: 1.0).setFill()
NSBezierPath(ovalIn: NSRect(x: 204, y: 319, width: 8, height: 8)).fill()
NSBezierPath(ovalIn: NSRect(x: 276, y: 319, width: 8, height: 8)).fill()

// Right typography stack
let textX: CGFloat = 446

// Top eyebrow label
let eyebrowAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 16, weight: .semibold),
    .foregroundColor: NSColor(calibratedRed: 0.46, green: 0.75, blue: 0.98, alpha: 1.0),
    .kern: 1.4,
]
("OPEN-SOURCE MACOS UTILITY  |  V1.0.1" as NSString).draw(at: NSPoint(x: textX, y: 444), withAttributes: eyebrowAttrs)

// Main title
let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 54, weight: .bold),
    .foregroundColor: NSColor(calibratedWhite: 0.97, alpha: 1.0),
]
("OpenPhone" as NSString).draw(at: NSPoint(x: textX, y: 368), withAttributes: titleAttrs)
("Legacy Patcher" as NSString).draw(at: NSPoint(x: textX, y: 304), withAttributes: titleAttrs)

// Subtitle
let subAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 22, weight: .regular),
    .foregroundColor: NSColor(calibratedWhite: 0.74, alpha: 1.0),
]
("iOS 18.7.12 tethered installer, boot utility & live patcher\nfor iPhone 7 and iPhone 7 Plus (A10 / T8010)." as NSString)
    .draw(in: NSRect(x: textX, y: 214, width: 740, height: 74), withAttributes: subAttrs)

// Pill chips row
let pills = ["macOS 10.15+ Universal", "Thermal 58C", "AudioFix", "Qualcomm SMS", "7 Languages + RTL"]
var pillX = textX
let pillY: CGFloat = 152
let pillFont = NSFont.systemFont(ofSize: 14.5, weight: .medium)
for label in pills {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: pillFont,
        .foregroundColor: NSColor(calibratedWhite: 0.90, alpha: 1.0),
    ]
    let size = (label as NSString).size(withAttributes: attrs)
    let rect = NSRect(x: pillX, y: pillY, width: size.width + 26, height: 34)
    let path = NSBezierPath(roundedRect: rect, xRadius: 17, yRadius: 17)
    NSColor(calibratedWhite: 1.0, alpha: 0.08).setFill()
    path.fill()
    NSColor(calibratedWhite: 1.0, alpha: 0.18).setStroke()
    path.lineWidth = 1
    path.stroke()
    (label as NSString).draw(at: NSPoint(x: pillX + 13, y: pillY + 8), withAttributes: attrs)
    pillX += rect.width + 10
}

// Bottom URL signature
let urlAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.monospacedSystemFont(ofSize: 15, weight: .regular),
    .foregroundColor: NSColor(calibratedWhite: 0.56, alpha: 1.0),
]
("github.com/Alisina7/OpenPhone-Legacy-Patcher" as NSString).draw(at: NSPoint(x: textX, y: 92), withAttributes: urlAttrs)

NSGraphicsContext.restoreGraphicsState()

let data = rep.representation(using: .png, properties: [:])!
try! data.write(to: URL(fileURLWithPath: outPath))
print("Rendered social preview: \(outPath) (\(Int(W))x\(Int(H)))")
