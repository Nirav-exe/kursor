import AppKit

/// Kursor's menu bar mark: the app icon's "|<" (a keycap bar with three stripe notches,
/// and a mouse-pointer arrowhead), drawn as a template image so macOS tints it for light
/// and dark menu bars.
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
            NSColor.black.setFill()

            // "|": the keycap bar, with three notches where the icon has its RGB stripes.
            let bar = NSBezierPath(roundedRect: NSRect(x: 282, y: 262, width: 128, height: 500), xRadius: 40, yRadius: 40)
            for y in [584.0, 644, 704] {
                bar.append(NSBezierPath(rect: NSRect(x: 282, y: y, width: 128, height: 28)).reversed)
            }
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
            dart.fill()
            NSColor.black.setStroke()
            dart.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Kursor"
        return image
    }
}
