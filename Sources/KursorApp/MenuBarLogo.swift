import AppKit
import KursorCore

/// Kursor's menu bar mark: the app icon's "|<" (a keycap bar with three stripe notches,
/// and a mouse-pointer arrowhead) as a small one-colour template, so macOS draws it white on a
/// dark menu bar and black on a light one, like the system icons.
enum MenuBarLogo {
    /// A 16 pt image with a 12 pt mark centred in it. Kursor Dev has "DEV" written after the mark,
    /// so it can't be mistaken for the everyday app.
    static func image(height: CGFloat = 16, markHeight: CGFloat = 12,
                      development: Bool = AppVariant.isDevelopment) -> NSImage {
        let tag = development ? NSAttributedString(string: "DEV", attributes: [
            .font: NSFont.systemFont(ofSize: 9, weight: .heavy), .foregroundColor: NSColor.black,
        ]) : nil
        // Drawn in the app icon's 1024-unit space, cropped to the mark (x 262…782, y 242…782).
        let crop = CGRect(x: 262, y: 242, width: 520, height: 540)
        let scale = markHeight / crop.height
        let markWidth = (crop.width * scale).rounded(.up)
        let size = NSSize(width: markWidth + (tag.map { $0.size().width.rounded(.up) + 3 } ?? 0), height: height)
        let image = NSImage(size: size, flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            if let tag { tag.draw(at: NSPoint(x: markWidth + 3, y: (height - tag.size().height) / 2)) }
            ctx.translateBy(x: 0, y: (height - markHeight) / 2)
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -crop.minX, y: -crop.minY)
            // "|": the keycap bar, with three notches where the icon has its RGB stripes.
            let bar = NSBezierPath(roundedRect: NSRect(x: 282, y: 262, width: 128, height: 500), xRadius: 40, yRadius: 40)
            for y in [584.0, 644, 704] {
                bar.append(NSBezierPath(rect: NSRect(x: 282, y: y, width: 128, height: 28)).reversed)
            }
            NSColor.black.setFill()   // a template: only the shape matters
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
        image.accessibilityDescription = development ? "Kursor Dev" : "Kursor"
        return image
    }
}
