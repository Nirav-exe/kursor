import AppKit

/// Kursor's menu bar mark: the app icon's "|<" (a keycap bar with three stripe notches,
/// and a mouse-pointer arrowhead), in colour: a red keyboard bar and a blue pointer.
enum MenuBarLogo {
    static func image(height: CGFloat = 14) -> NSImage {
        // Drawn in the app icon's 1024-unit space, cropped to the mark (x 262…782, y 242…782).
        let crop = CGRect(x: 262, y: 242, width: 520, height: 540)
        let scale = height / crop.height
        let size = NSSize(width: (crop.width * scale).rounded(.up), height: height)
        let image = NSImage(size: size, flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -crop.minX, y: -crop.minY)
            // "|": the keycap bar, with three notches where the icon has its RGB stripes.
            let bar = NSBezierPath(roundedRect: NSRect(x: 282, y: 262, width: 128, height: 500), xRadius: 40, yRadius: 40)
            for y in [584.0, 644, 704] {
                bar.append(NSBezierPath(rect: NSRect(x: 282, y: y, width: 128, height: 28)).reversed)
            }
            NSColor(srgbRed: 1.0, green: 0.30, blue: 0.33, alpha: 1).setFill()   // red, #FF4D54
            bar.fill()

            // "<": the notched pointer arrowhead.
            let dart = NSBezierPath()
            dart.move(to: NSPoint(x: 446, y: 512))
            dart.line(to: NSPoint(x: 752, y: 262))
            dart.line(to: NSPoint(x: 600, y: 512))
            dart.line(to: NSPoint(x: 752, y: 762))
            dart.close()
            dart.lineJoinStyle = .round
            dart.lineWidth = 28
            let blue = NSColor(srgbRed: 0.26, green: 0.52, blue: 1.0, alpha: 1)    // blue, #4285FF
            blue.setFill()
            dart.fill()
            blue.setStroke()
            dart.stroke()
            return true
        }
        image.isTemplate = false   // keep the colours
        image.accessibilityDescription = "Kursor"
        return image
    }
}
