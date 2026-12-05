// Draws Kursor's app icon and builds Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift   (run from the repository root)
//
// Style follows docs/design.md: forest-green rounded square (#12261F) with soft mint
// and sky glows, a glassy cream keycap with a bright top edge, and a mint cursor arrow.
import AppKit

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let px = Int(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024   // design on a 1024 grid

    // Base: macOS icon grid, 824 px rounded square centred in 1024.
    let base = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let basePath = NSBezierPath(roundedRect: base, xRadius: 185 * s, yRadius: 185 * s)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 24 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    hex(0x12261F).setFill()
    basePath.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    basePath.addClip()
    NSGradient(colors: [hex(0x9FD9B8, 0.55), hex(0x9FD9B8, 0)])!
        .draw(fromCenter: NSPoint(x: 260 * s, y: 820 * s), radius: 0,
              toCenter: NSPoint(x: 260 * s, y: 820 * s), radius: 520 * s, options: [])
    NSGradient(colors: [hex(0x8EC5EC, 0.45), hex(0x8EC5EC, 0)])!
        .draw(fromCenter: NSPoint(x: 820 * s, y: 180 * s), radius: 0,
              toCenter: NSPoint(x: 820 * s, y: 180 * s), radius: 520 * s, options: [])
    NSGraphicsContext.restoreGraphicsState()
    // Rim light on the base.
    hex(0xFFFFFF, 0.18).setStroke()
    basePath.lineWidth = 4 * s
    basePath.stroke()

    // Glass keycap.
    let cap = NSRect(x: 250 * s, y: 300 * s, width: 440 * s, height: 440 * s)
    let capPath = NSBezierPath(roundedRect: cap, xRadius: 96 * s, yRadius: 96 * s)
    NSGraphicsContext.saveGraphicsState()
    let capShadow = NSShadow()
    capShadow.shadowColor = NSColor.black.withAlphaComponent(0.4)
    capShadow.shadowBlurRadius = 30 * s
    capShadow.shadowOffset = NSSize(width: 0, height: -16 * s)
    capShadow.set()
    hex(0xF1ECDA, 0.30).setFill()
    capPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [hex(0xFFFFFF, 0.42), hex(0xFFFFFF, 0.06), hex(0xFFFFFF, 0.14)],
               atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
        .draw(in: capPath, angle: -90)
    // Specular edge: bright at the top-left, fading round the sides.
    NSGradient(colors: [hex(0xFFFFFF, 0.95), hex(0xFFFFFF, 0.2), hex(0xFFFFFF, 0.6)])!
        .draw(in: capPath.outline(width: 7 * s), angle: -45)
    // Inner dish of the key.
    let dish = NSBezierPath(roundedRect: cap.insetBy(dx: 70 * s, dy: 70 * s), xRadius: 60 * s, yRadius: 60 * s)
    hex(0xFFFFFF, 0.10).setFill()
    dish.fill()

    // Mint cursor arrow over the key's lower right.
    let arrow = NSBezierPath()
    let o = NSPoint(x: 540 * s, y: 560 * s)   // tip
    func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: o.x + x * s, y: o.y - y * s) }
    arrow.move(to: p(0, 0))
    arrow.line(to: p(0, 300))
    arrow.line(to: p(72, 232))
    arrow.line(to: p(122, 340))
    arrow.line(to: p(170, 318))
    arrow.line(to: p(120, 212))
    arrow.line(to: p(214, 212))
    arrow.close()
    arrow.lineJoinStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let arrowShadow = NSShadow()
    arrowShadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
    arrowShadow.shadowBlurRadius = 18 * s
    arrowShadow.shadowOffset = NSSize(width: 0, height: -8 * s)
    arrowShadow.set()
    hex(0x9FD9B8).setFill()
    arrow.fill()
    NSGraphicsContext.restoreGraphicsState()
    hex(0x12261F).setStroke()
    arrow.lineWidth = 16 * s
    arrow.stroke()
    hex(0x9FD9B8).setFill()
    arrow.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

extension NSBezierPath {
    /// A ring of the given width along this path, for gradient strokes.
    func outline(width: CGFloat) -> NSBezierPath {
        let cg = self.cgPath.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
        return NSBezierPath(cgPath: cg)
    }
}

let root = FileManager.default.currentDirectoryPath
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        let data = drawIcon(size: CGFloat(base * scale)).representation(using: .png, properties: [:])!
        try data.write(to: iconset.appendingPathComponent(name))
    }
}
try drawIcon(size: 1024).representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: "\(root)/docs/screenshots/app-icon.png"))

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", "\(root)/Resources/AppIcon.icns"]
try task.run()
task.waitUntilExit()
guard task.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote Resources/AppIcon.icns and docs/screenshots/app-icon.png")
