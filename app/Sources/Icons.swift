import Cocoa

/// Vector icons drawn with NSBezierPath so the app stays 100% compatible with macOS 10.15 Catalina
/// (no SF Symbols macOS 11+ dependency) and uses zero emojis.
enum Icons {
    enum Kind: CaseIterable {
        case appEmblem
        case buildInstall
        case bootTethered
        case livePatches
        case diagnostics
        case settings
        case refresh
        case console
        case folder
        case usb
        case chevronForward
    }

    static func image(_ kind: Kind, size: CGFloat = 22, template: Bool = true) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let scale = min(rect.width, rect.height) / 24.0
            ctx.saveGState()
            ctx.scaleBy(x: scale, y: scale)
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()
            draw(kind)
            ctx.restoreGState()
            return true
        }
        img.isTemplate = template
        return img
    }

    private static func stroke(_ path: NSBezierPath, width: CGFloat = 1.75) {
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func draw(_ kind: Kind) {
        switch kind {
        case .appEmblem:
            let body = NSBezierPath(roundedRect: NSRect(x: 5.5, y: 2.5, width: 13, height: 19), xRadius: 2.6, yRadius: 2.6)
            stroke(body, width: 1.7)
            let screen = NSBezierPath(roundedRect: NSRect(x: 7.5, y: 6.5, width: 9, height: 11.5), xRadius: 0.7, yRadius: 0.7)
            stroke(screen, width: 1.2)
            let home = NSBezierPath(ovalIn: NSRect(x: 10.6, y: 3.4, width: 2.8, height: 2.8))
            stroke(home, width: 1.1)
            let trace = NSBezierPath()
            trace.move(to: NSPoint(x: 9.2, y: 12.2))
            trace.line(to: NSPoint(x: 11.0, y: 12.2))
            trace.line(to: NSPoint(x: 12.0, y: 14.3))
            trace.line(to: NSPoint(x: 13.4, y: 10.2))
            trace.line(to: NSPoint(x: 14.8, y: 12.2))
            stroke(trace, width: 1.25)

        case .buildInstall:
            let chip = NSBezierPath(roundedRect: NSRect(x: 6.5, y: 6.5, width: 11, height: 11), xRadius: 2.0, yRadius: 2.0)
            stroke(chip)
            let core = NSBezierPath(roundedRect: NSRect(x: 9.6, y: 9.6, width: 4.8, height: 4.8), xRadius: 0.8, yRadius: 0.8)
            core.fill()
            let pins = NSBezierPath()
            for p in [9.0, 12.0, 15.0] as [CGFloat] {
                pins.move(to: NSPoint(x: p, y: 17.5)); pins.line(to: NSPoint(x: p, y: 20.5))
                pins.move(to: NSPoint(x: p, y: 6.5));  pins.line(to: NSPoint(x: p, y: 3.5))
                pins.move(to: NSPoint(x: 6.5, y: p));  pins.line(to: NSPoint(x: 3.5, y: p))
                pins.move(to: NSPoint(x: 17.5, y: p)); pins.line(to: NSPoint(x: 20.5, y: p))
            }
            stroke(pins, width: 1.55)

        case .bootTethered:
            let ring = NSBezierPath()
            ring.appendArc(withCenter: NSPoint(x: 12, y: 11.5), radius: 7.4, startAngle: 128, endAngle: 52, clockwise: false)
            stroke(ring, width: 1.85)
            let stem = NSBezierPath()
            stem.move(to: NSPoint(x: 12, y: 12.0))
            stem.line(to: NSPoint(x: 12, y: 20.2))
            stroke(stem, width: 1.9)

        case .livePatches:
            let shield = NSBezierPath()
            shield.move(to: NSPoint(x: 12, y: 21))
            shield.line(to: NSPoint(x: 19, y: 17.8))
            shield.line(to: NSPoint(x: 19, y: 11.2))
            shield.curve(to: NSPoint(x: 12, y: 3.2), controlPoint1: NSPoint(x: 19, y: 7.2), controlPoint2: NSPoint(x: 16.0, y: 4.5))
            shield.curve(to: NSPoint(x: 5, y: 11.2), controlPoint1: NSPoint(x: 8.0, y: 4.5), controlPoint2: NSPoint(x: 5, y: 7.2))
            shield.line(to: NSPoint(x: 5, y: 17.8))
            shield.close()
            stroke(shield, width: 1.7)
            let check = NSBezierPath()
            check.move(to: NSPoint(x: 8.7, y: 12.0))
            check.line(to: NSPoint(x: 11.2, y: 9.5))
            check.line(to: NSPoint(x: 15.6, y: 14.3))
            stroke(check, width: 1.8)

        case .diagnostics:
            let frame = NSBezierPath(roundedRect: NSRect(x: 3.5, y: 5.0, width: 17, height: 14), xRadius: 2.2, yRadius: 2.2)
            stroke(frame, width: 1.65)
            let wave = NSBezierPath()
            wave.move(to: NSPoint(x: 5.5, y: 12.0))
            wave.line(to: NSPoint(x: 8.4, y: 12.0))
            wave.line(to: NSPoint(x: 10.2, y: 16.2))
            wave.line(to: NSPoint(x: 12.6, y: 7.8))
            wave.line(to: NSPoint(x: 14.8, y: 13.8))
            wave.line(to: NSPoint(x: 16.0, y: 12.0))
            wave.line(to: NSPoint(x: 18.5, y: 12.0))
            stroke(wave, width: 1.65)

        case .settings:
            let center = NSPoint(x: 12, y: 12)
            let inner = NSBezierPath(ovalIn: NSRect(x: 9.0, y: 9.0, width: 6.0, height: 6.0))
            stroke(inner, width: 1.7)
            let outer = NSBezierPath(ovalIn: NSRect(x: 5.8, y: 5.8, width: 12.4, height: 12.4))
            stroke(outer, width: 1.6)
            let teeth = NSBezierPath()
            for i in 0..<8 {
                let a = CGFloat(i) * (.pi / 4.0)
                let p1 = NSPoint(x: center.x + cos(a) * 6.4, y: center.y + sin(a) * 6.4)
                let p2 = NSPoint(x: center.x + cos(a) * 9.0, y: center.y + sin(a) * 9.0)
                teeth.move(to: p1); teeth.line(to: p2)
            }
            stroke(teeth, width: 2.1)

        case .refresh:
            let arc = NSBezierPath()
            arc.appendArc(withCenter: NSPoint(x: 12, y: 12), radius: 7.2, startAngle: 42, endAngle: 330, clockwise: false)
            stroke(arc, width: 1.8)
            let head = NSBezierPath()
            head.move(to: NSPoint(x: 15.6, y: 18.8))
            head.line(to: NSPoint(x: 18.6, y: 16.5))
            head.line(to: NSPoint(x: 14.5, y: 15.2))
            stroke(head, width: 1.7)

        case .console:
            let box = NSBezierPath(roundedRect: NSRect(x: 3.5, y: 5.0, width: 17, height: 14), xRadius: 2.2, yRadius: 2.2)
            stroke(box, width: 1.65)
            let prompt = NSBezierPath()
            prompt.move(to: NSPoint(x: 7.5, y: 14.6))
            prompt.line(to: NSPoint(x: 10.7, y: 12.0))
            prompt.line(to: NSPoint(x: 7.5, y: 9.4))
            prompt.move(to: NSPoint(x: 12.2, y: 9.4))
            prompt.line(to: NSPoint(x: 16.4, y: 9.4))
            stroke(prompt, width: 1.7)

        case .folder:
            let p = NSBezierPath()
            p.move(to: NSPoint(x: 3.5, y: 6.2))
            p.line(to: NSPoint(x: 3.5, y: 17.5))
            p.line(to: NSPoint(x: 9.2, y: 17.5))
            p.line(to: NSPoint(x: 11.2, y: 15.4))
            p.line(to: NSPoint(x: 20.5, y: 15.4))
            p.line(to: NSPoint(x: 20.5, y: 6.2))
            p.close()
            stroke(p, width: 1.65)

        case .usb:
            let p = NSBezierPath()
            p.move(to: NSPoint(x: 12, y: 4.5)); p.line(to: NSPoint(x: 12, y: 18.5))
            p.move(to: NSPoint(x: 12, y: 10.0)); p.line(to: NSPoint(x: 7.8, y: 13.0)); p.line(to: NSPoint(x: 7.8, y: 15.2))
            p.move(to: NSPoint(x: 12, y: 11.8)); p.line(to: NSPoint(x: 16.2, y: 14.6)); p.line(to: NSPoint(x: 16.2, y: 16.4))
            stroke(p, width: 1.6)
            NSBezierPath(ovalIn: NSRect(x: 10.4, y: 3.0, width: 3.2, height: 3.2)).fill()
            NSBezierPath(ovalIn: NSRect(x: 6.6, y: 14.8, width: 2.4, height: 2.4)).fill()
            NSBezierPath(rect: NSRect(x: 15.0, y: 16.0, width: 2.4, height: 2.4)).fill()
            let tri = NSBezierPath()
            tri.move(to: NSPoint(x: 12, y: 21.0))
            tri.line(to: NSPoint(x: 10.2, y: 18.0))
            tri.line(to: NSPoint(x: 13.8, y: 18.0))
            tri.close()
            tri.fill()

        case .chevronForward:
            let p = NSBezierPath()
            if L10n.shared.isRTL {
                p.move(to: NSPoint(x: 14.5, y: 6.5))
                p.line(to: NSPoint(x: 9.0, y: 12.0))
                p.line(to: NSPoint(x: 14.5, y: 17.5))
            } else {
                p.move(to: NSPoint(x: 9.5, y: 6.5))
                p.line(to: NSPoint(x: 15.0, y: 12.0))
                p.line(to: NSPoint(x: 9.5, y: 17.5))
            }
            stroke(p, width: 1.85)
        }
    }
}
