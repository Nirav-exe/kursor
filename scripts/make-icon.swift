// Draws Kursor's "K" monogram: the app icon (Resources/AppIcon.icns, preview in
// docs/screenshots/app-icon.png) and the menu bar template image
// (Resources/MenuBarIcon.png and MenuBarIcon@2x.png).
// Usage: swift scripts/make-icon.swift   (run from the repository root)
//
// Style follows docs/design.md ("Logo"): forest-green rounded square (#12261F) with soft
// mint and sky glows, and a glassy K whose leg is a cursor arrow clicking the K.
// The K is built from paths, not a font, so it renders the same on every Mac.
import AppKit

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

// MARK: - The monogram, on a 1024 grid (y up)

/// A straight band of the given width from `a` to `b`, as a closed polygon.
func band(_ a: CGPoint, _ b: CGPoint, width: CGFloat) -> CGPath {
    let dx = b.x - a.x, dy = b.y - a.y, len = hypot(dx, dy)
    let nx = -dy / len * width / 2, ny = dx / len * width / 2
    let p = CGMutablePath()
    p.addLines(between: [CGPoint(x: a.x + nx, y: a.y + ny), CGPoint(x: b.x + nx, y: b.y + ny),
                         CGPoint(x: b.x - nx, y: b.y - ny), CGPoint(x: a.x - nx, y: a.y - ny)])
    p.closeSubpath()
    return p
}

/// A classic pointer, laid along `dir` (unit vector from the tip to the tail): a straight edge
/// on the lower-left that doubles as the K's leg, and one wing and the tail on the upper-right.
func cursorArrow(tip: CGPoint, dir: CGPoint, wingAt: CGFloat, wing: CGFloat, notchAt: CGFloat,
                 tail: CGFloat, length: CGFloat) -> CGPath {
    let n = CGPoint(x: -dir.y, y: dir.x)     // points to the upper-right side of the leg
    func at(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        CGPoint(x: tip.x + dir.x * along + n.x * across, y: tip.y + dir.y * along + n.y * across)
    }
    let p = CGMutablePath()
    p.addLines(between: [at(0, 0), at(wingAt, wing), at(notchAt, tail * 0.62), at(length, tail * 0.62),
                         at(length, -tail * 0.38)])
    p.closeSubpath()
    return p
}

struct Monogram {
    var k: CGPath        // stem and arm, one piece
    var cursor: CGPath   // the leg, drawn as a cursor arrow
    var all: CGPath { k.union(cursor) }
}

/// The K. `joined` closes the gap between the cursor and the K (used at tiny sizes and in
/// the menu bar, where a hairline gap would only blur).
func monogram(joined: Bool = false) -> Monogram {
    let bottom: CGFloat = 268, top: CGFloat = 756
    let box = CGPath(rect: CGRect(x: 0, y: bottom, width: 1024, height: top - bottom), transform: nil)
    let stem = CGPath(roundedRect: CGRect(x: 290, y: bottom, width: 128, height: top - bottom),
                      cornerWidth: 18, cornerHeight: 18, transform: nil)
    let arm = band(CGPoint(x: 360, y: 470), CGPoint(x: 760, y: 820), width: 124).intersection(box)
    let k = stem.union(arm)

    let dirRaw = CGPoint(x: 0.62, y: -0.78), dl = hypot(dirRaw.x, dirRaw.y)
    let dir = CGPoint(x: dirRaw.x / dl, y: dirRaw.y / dl)
    let tip = joined ? CGPoint(x: 444, y: 520) : CGPoint(x: 478, y: 484)
    let cursor = cursorArrow(tip: tip, dir: dir, wingAt: 220, wing: 158, notchAt: 172, tail: 140, length: 600)
        .intersection(box)
    return Monogram(k: k, cursor: cursor)
}

/// Moves the monogram so its bounding box is centred on (cx, cy) of the 1024 grid, scaled by `scale`.
func placed(_ path: CGPath, bounds: CGRect, cx: CGFloat, cy: CGFloat, scale: CGFloat) -> CGPath {
    var t = CGAffineTransform(translationX: cx, y: cy)
        .scaledBy(x: scale, y: scale)
        .translatedBy(x: -bounds.midX, y: -bounds.midY)
    return path.copy(using: &t)!
}

// MARK: - App icon

func newRep(_ px: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
}

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = newRep(Int(size))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024            // design on a 1024 grid
    let small = size < 64          // 16 and 32 px: fewer, bolder details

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
              toCenter: NSPoint(x: 260 * s, y: 820 * s), radius: 560 * s, options: [])
    NSGradient(colors: [hex(0x8EC5EC, 0.45), hex(0x8EC5EC, 0)])!
        .draw(fromCenter: NSPoint(x: 820 * s, y: 180 * s), radius: 0,
              toCenter: NSPoint(x: 820 * s, y: 180 * s), radius: 520 * s, options: [])
    NSGraphicsContext.restoreGraphicsState()
    hex(0xFFFFFF, 0.18).setStroke()      // rim light on the base
    basePath.lineWidth = max(1, 4 * s)
    basePath.stroke()

    // The monogram, centred optically on the base.
    let m = monogram(joined: small)
    let b = m.all.boundingBoxOfPath
    let glyphScale: CGFloat = small ? 1.12 : 1.0
    func place(_ p: CGPath) -> NSBezierPath {
        var t = CGAffineTransform(scaleX: s, y: s)
        return NSBezierPath(cgPath: placed(p, bounds: b, cx: 512, cy: 512, scale: glyphScale).copy(using: &t)!)
    }
    let kPath = place(m.k), cursorPath = place(m.cursor), allPath = place(m.all)

    // Soft drop shadow, cast from an off-canvas copy so none of it shows through the glass.
    NSGraphicsContext.saveGraphicsState()
    let away = 4 * size
    let glyphShadow = NSShadow()
    glyphShadow.shadowColor = NSColor.black.withAlphaComponent(small ? 0.35 : 0.42)
    glyphShadow.shadowBlurRadius = 30 * s
    glyphShadow.shadowOffset = NSSize(width: -away, height: -16 * s)
    glyphShadow.set()
    let offCanvas = allPath.copy() as! NSBezierPath
    offCanvas.transform(using: AffineTransform(translationByX: away, byY: 0))
    NSColor.black.setFill()
    offCanvas.fill()
    NSGraphicsContext.restoreGraphicsState()

    if small {
        // Tiny sizes: near-solid cream K and mint cursor, no glow or rim, so it reads as a K.
        hex(0xF1ECDA, 0.97).setFill()
        kPath.fill()
        hex(0x9FD9B8).setFill()
        cursorPath.fill()
    } else {
        // Glass K: translucent cream, a little clearer towards the bottom so the glows show through.
        NSGradient(colors: [hex(0xFBF8EE, 0.95), hex(0xEEF3E8, 0.84), hex(0xDAEFE4, 0.76)],
                   atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
            .draw(in: kPath, angle: -60)
        // Mint glass cursor.
        NSGradient(colors: [hex(0xC8F0D9, 0.96), hex(0x9FD9B8, 0.92), hex(0x84C8A4, 0.90)],
                   atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
            .draw(in: cursorPath, angle: -45)

        for path in [kPath, cursorPath] {
            NSGraphicsContext.saveGraphicsState()
            path.addClip()
            // Refraction: a soft sky-tinted light caught along the lower-right inside edge.
            NSGraphicsContext.saveGraphicsState()
            let inner = NSShadow()
            inner.shadowColor = hex(0xE9F6FF, 0.55)
            inner.shadowBlurRadius = 22 * s
            inner.shadowOffset = NSSize(width: -10 * s, height: 10 * s)
            inner.set()
            let ring = NSBezierPath(rect: path.bounds.insetBy(dx: -200 * s, dy: -200 * s))
            ring.append(path.reversed)
            hex(0x12261F).setFill()
            ring.fill()
            NSGraphicsContext.restoreGraphicsState()
            // Fine specular rim: bright at the top-left, fading round the sides.
            NSGradient(colors: [hex(0xFFFFFF, 0.95), hex(0xFFFFFF, 0.12), hex(0xFFFFFF, 0.40)],
                       atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
                .draw(in: path.outline(width: 9 * s), angle: -45)
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

// MARK: - Menu bar template

/// Black monogram on transparent, for an NSImage marked as a template (18 x 18 pt).
func drawMenuBarIcon(pixels: Int) -> NSBitmapImageRep {
    let rep = newRep(pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let size = CGFloat(pixels)
    let all = monogram(joined: true).all
    let b = all.boundingBoxOfPath
    let fit = size * 0.9 / max(b.width, b.height)          // ~1 pt of air at 18 pt
    var t = CGAffineTransform(translationX: size / 2, y: size / 2)
        .scaledBy(x: fit, y: fit)
        .translatedBy(x: -b.midX, y: -b.midY)
    NSColor.black.setFill()
    NSBezierPath(cgPath: all.copy(using: &t)!).fill()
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

// MARK: - Output

func png(_ rep: NSBitmapImageRep) -> Data { rep.representation(using: .png, properties: [:])! }

let root = FileManager.default.currentDirectoryPath
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try png(drawIcon(size: CGFloat(base * scale))).write(to: iconset.appendingPathComponent(name))
    }
}
try png(drawIcon(size: 1024)).write(to: URL(fileURLWithPath: "\(root)/docs/screenshots/app-icon.png"))
try png(drawMenuBarIcon(pixels: 18)).write(to: URL(fileURLWithPath: "\(root)/Resources/MenuBarIcon.png"))
try png(drawMenuBarIcon(pixels: 36)).write(to: URL(fileURLWithPath: "\(root)/Resources/MenuBarIcon@2x.png"))

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", "\(root)/Resources/AppIcon.icns"]
try task.run()
task.waitUntilExit()
guard task.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote Resources/AppIcon.icns, Resources/MenuBarIcon(@2x).png and docs/screenshots/app-icon.png")
print("Iconset: \(iconset.path)")
