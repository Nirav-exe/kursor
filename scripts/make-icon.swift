// Draws Kursor's "K" monogram: the app icon (Resources/AppIcon.icns, preview in
// docs/screenshots/app-icon.png) and the menu bar template image
// (Resources/MenuBarIcon.png and MenuBarIcon@2x.png).
// Usage: swift scripts/make-icon.swift   (run from the repository root)
//
// Style follows docs/design.md ("Logo"): a sibling of the nirav-blog "N" favicon, a butter
// (#F3D36B) rounded tile with a thick navy (#1C2340) rim and a bold, flat, geometric navy K,
// finished with Liquid Glass (top sheen, specular inner rim, soft inner shadow).
// The K is built from straight path segments, not a font, so it renders the same on every Mac.
import AppKit

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

let butter: UInt32 = 0xF3D36B, navy: UInt32 = 0x1C2340

// MARK: - Geometry, in the favicon's 64-unit grid (y down, like the SVG)

/// The favicon's N for reference: `M18 47V17h9l11 17V17h8v30h-9L26 30v17z`.
/// The K uses the same box (x 18...46, y 17...47), an 8-unit stem, diagonals about 10 units
/// wide measured across, and flat horizontal cuts at the top and bottom.
let kPoints: [CGPoint] = [
    (18, 17), (26, 17), (26, 29.5), (36, 17), (46, 17), (34.6, 31.2),
    (46.5, 47), (36.4, 47), (26, 32.8), (26, 47), (18, 47),
].map { CGPoint(x: $0.0, y: $0.1) }

/// The K as a path in a target rect: `unit` is the size of one favicon unit, `origin` is where
/// favicon (0, 0) lands, with y flipped for AppKit.
func kPath(origin: CGPoint, unit: CGFloat, height: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    for (i, q) in kPoints.enumerated() {
        let pt = NSPoint(x: origin.x + q.x * unit, y: origin.y + (64 - q.y) * unit)
        i == 0 ? p.move(to: pt) : p.line(to: pt)
    }
    p.close()
    return p
}

// MARK: - App icon

func newRep(_ px: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
}

/// Paints a soft glow of `color` inside `path`, cast from the region just outside it, offset by
/// `offset` (so light or shade hugs the edge opposite the offset).
func innerShadow(_ path: NSBezierPath, color: NSColor, blur: CGFloat, offset: NSSize) {
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    let sh = NSShadow()
    sh.shadowColor = color
    sh.shadowBlurRadius = blur
    sh.shadowOffset = offset
    sh.set()
    let ring = NSBezierPath(rect: path.bounds.insetBy(dx: -4 * blur - 200, dy: -4 * blur - 200))
    ring.append(path.reversed)
    ring.windingRule = .evenOdd
    NSColor.black.setFill()
    ring.fill()
    NSGraphicsContext.restoreGraphicsState()
}

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = newRep(Int(size))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024             // design on a 1024 grid
    let small = size < 64           // 16 and 32 px: flat, no fine glass details
    // One favicon unit: the 64-unit favicon maps onto the 824 px tile. At 16 and 32 px the tile
    // snaps to whole pixels and the rim to at least 1 px, so the edges stay crisp.
    var tileOrigin = 100 * s, tileSize = 824 * s
    if small { tileOrigin = (tileOrigin - 0.4).rounded(); tileSize = size - 2 * tileOrigin }
    let unit = tileSize / 64
    let origin = CGPoint(x: tileOrigin, y: tileOrigin)
    let border = small ? max(1, (4 * unit).rounded()) : 4 * unit

    // Tile: the favicon's 60-unit square with a 4-unit stroke, so the outside is the full
    // 64 units (radius 16 units) and the butter face is inset 4 units (radius 12).
    let outer = NSRect(x: origin.x, y: origin.y, width: tileSize, height: tileSize)
    let outerPath = NSBezierPath(roundedRect: outer, xRadius: 16 * unit, yRadius: 16 * unit)
    let face = outer.insetBy(dx: border, dy: border)
    let faceRadius = 16 * unit - border
    let facePath = NSBezierPath(roundedRect: face, xRadius: faceRadius, yRadius: faceRadius)
    let k = kPath(origin: origin, unit: unit, height: size)

    // Soft drop shadow under the tile.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowBlurRadius = 24 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    hex(navy).setFill()
    outerPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    if small {
        hex(butter).setFill()
        facePath.fill()
        hex(navy).setFill()
        k.fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    // Navy rim: a touch lighter at the top, like a glass bezel catching light.
    NSGradient(colors: [hex(0x2C3866), hex(navy), hex(0x151A32)],
               atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
        .draw(in: outerPath, angle: -90)
    hex(0xFFFFFF, 0.22).setStroke()          // hairline on the outside edge
    outerPath.lineWidth = 3 * s
    outerPath.stroke()

    // Butter face with slight depth: lighter at the top, warmer at the bottom.
    NSGradient(colors: [hex(0xF8E08A), hex(butter), hex(0xE8C252)],
               atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
        .draw(in: facePath, angle: -90)


    // Soft inner shadow along the bottom of the face, under the glass.
    innerShadow(facePath, color: hex(0x7A5A10, 0.45), blur: 40 * s, offset: NSSize(width: 0, height: 22 * s))

    // Glass sheen: a bright band across the top, ending in a gentle curve.
    NSGraphicsContext.saveGraphicsState()
    facePath.addClip()
    let sheen = NSBezierPath()
    let top = face.maxY, l = face.minX, r = face.maxX
    sheen.move(to: NSPoint(x: l, y: top))
    sheen.line(to: NSPoint(x: l, y: top - 300 * s))
    sheen.curve(to: NSPoint(x: r, y: top - 230 * s),
                controlPoint1: NSPoint(x: l + 240 * s, y: top - 220 * s),
                controlPoint2: NSPoint(x: r - 260 * s, y: top - 170 * s))
    sheen.line(to: NSPoint(x: r, y: top))
    sheen.close()
    NSGradient(colors: [hex(0xFFFFFF, 0.50), hex(0xFFFFFF, 0.15), hex(0xFFFFFF, 0.0)],
               atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
        .draw(in: sheen, angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Fine specular rim just inside the navy border: brightest at the top-left.
    NSGraphicsContext.saveGraphicsState()
    facePath.addClip()
    let rim = NSBezierPath(roundedRect: face.insetBy(dx: 5 * s, dy: 5 * s),
                           xRadius: faceRadius - 5 * s, yRadius: faceRadius - 5 * s)
    NSGradient(colors: [hex(0xFFFFFF, 0.95), hex(0xFFFFFF, 0.25), hex(0xFFFFFF, 0.05), hex(0xFFFFFF, 0.35)],
               atLocations: [0, 0.35, 0.7, 1], colorSpace: .sRGB)!
        .draw(in: rim.outline(width: 6 * s), angle: -45)
    NSGraphicsContext.restoreGraphicsState()

    drawGlassK(k, s: s, size: size)

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

/// The K as a piece of navy Liquid Glass lying on the tile.
func drawGlassK(_ k: NSBezierPath, s: CGFloat, size: CGFloat) {
    let kcg = k.cgPath
    let ctx = NSGraphicsContext.current!.cgContext
    let canvas = CGRect(x: 0, y: 0, width: size, height: size)

    // A soft shadow under the letter, cast from an off-canvas copy so it never shows through.
    NSGraphicsContext.saveGraphicsState()
    let away = 4096 * s
    let drop = NSShadow()
    drop.shadowColor = hex(0x5A3F00, 0.40)
    drop.shadowBlurRadius = 18 * s
    drop.shadowOffset = NSSize(width: -away, height: -10 * s)
    drop.set()
    let offCanvas = k.copy() as! NSBezierPath
    offCanvas.transform(using: AffineTransform(translationByX: away, byY: 0))
    NSColor.black.setFill()
    offCanvas.fill()
    NSGraphicsContext.restoreGraphicsState()

    // RGB underglow: rainbow light spilling out from under the glass onto the tile, like the
    // light under a backlit keycap; strongest just below the letter's lower edges.
    let glowMask = grayMask(size: size) {
        let sh = NSShadow()
        sh.shadowColor = .white
        sh.shadowBlurRadius = 28 * s
        sh.shadowOffset = NSSize(width: -4096 * s, height: -16 * s)
        sh.set()
        // A slightly fattened K, painted twice, so the light is bright at the edge then fades.
        let far = NSBezierPath(cgPath: kcg.union(kcg.copy(strokingWithWidth: 16 * s, lineCap: .round,
                                                                lineJoin: .round, miterLimit: 10)))
        far.transform(using: AffineTransform(translationByX: 4096 * s, byY: 0))
        NSColor.white.setFill()
        far.fill()
        far.fill()
    }
    ctx.saveGState()
    ctx.clip(to: canvas, mask: glowMask)
    rainbow(alpha: 0.82).draw(in: k.bounds.insetBy(dx: -50 * s, dy: -50 * s), angle: -20)
    ctx.restoreGState()

    // Body: still clearly navy, lightening toward the top like a lens.
    NSGradient(colors: [hex(0x3C4C8C), hex(0x252E5A), hex(navy), hex(0x141930)],
               atLocations: [0, 0.4, 0.75, 1], colorSpace: .sRGB)!
        .draw(in: k, angle: -90)

    // Soft inner glow all round the inside of the letter.
    innerShadow(k, color: hex(0x9DB4FF, 0.45), blur: 26 * s, offset: .zero)

    // Refraction: a darker edge along the bottom and right.
    innerShadow(k, color: hex(0x05070F, 0.75), blur: 9 * s, offset: NSSize(width: -7 * s, height: 7 * s))

    // Specular band across the upper part of the letter, inset so it follows the K's shape.
    let inset = kcg.subtracting(kcg.copy(strokingWithWidth: 30 * s, lineCap: .round, lineJoin: .round, miterLimit: 10))
    let b = kcg.boundingBoxOfPath
    let band = CGMutablePath()
    band.move(to: CGPoint(x: b.minX - 10, y: b.maxY + 10))
    band.addLine(to: CGPoint(x: b.minX - 10, y: b.maxY - b.height * 0.42))
    band.addCurve(to: CGPoint(x: b.maxX + 10, y: b.maxY - b.height * 0.30),
                  control1: CGPoint(x: b.midX - b.width * 0.1, y: b.maxY - b.height * 0.30),
                  control2: CGPoint(x: b.midX + b.width * 0.2, y: b.maxY - b.height * 0.24))
    band.addLine(to: CGPoint(x: b.maxX + 10, y: b.maxY + 10))
    band.closeSubpath()
    let highlight = NSBezierPath(cgPath: inset.intersection(band))
    NSGradient(colors: [hex(0xFFFFFF, 0.55), hex(0xFFFFFF, 0.20), hex(0xFFFFFF, 0.0)],
               atLocations: [0, 0.55, 1], colorSpace: .sRGB)!
        .draw(in: highlight, angle: -90)

    // The underglow faintly refracted: a thin prismatic band along the lower inner edge.
    let prismMask = grayMask(size: size) {
        k.addClip()
        let sh = NSShadow()
        sh.shadowColor = .white
        sh.shadowBlurRadius = 8 * s
        sh.shadowOffset = NSSize(width: 0, height: 11 * s)
        sh.set()
        let ring = NSBezierPath(rect: canvas.insetBy(dx: -200, dy: -200))
        ring.append(k.reversed)
        ring.windingRule = .evenOdd
        NSColor.black.setFill()
        ring.fill()
    }
    ctx.saveGState()
    k.addClip()
    ctx.clip(to: canvas, mask: prismMask)
    rainbow(alpha: 0.75).draw(in: k.bounds, angle: -20)
    ctx.restoreGState()

    // Crisp light rim along the top and left edges.
    innerShadow(k, color: hex(0xFFFFFF, 0.95), blur: 2.5 * s, offset: NSSize(width: 4 * s, height: -4 * s))
    // A whisper of rim on the lower edges too, as glass catches light all round.
    innerShadow(k, color: hex(0xFFFFFF, 0.22), blur: 2 * s, offset: NSSize(width: -3 * s, height: 3 * s))
}

/// Red to violet, saturated but blended, for the RGB underglow.
func rainbow(alpha: CGFloat) -> NSGradient {
    NSGradient(colors: [0xFF3B3B, 0xFF9500, 0xFFD60A, 0x34C759, 0x32D4F5, 0x2F6BFF, 0xAF52DE].map { hex($0, alpha) },
               atLocations: [0, 0.17, 0.33, 0.5, 0.67, 0.83, 1], colorSpace: .sRGB)!
}

/// A grayscale mask (white paints) drawn with AppKit at the icon's size.
func grayMask(size: CGFloat, _ draw: () -> Void) -> CGImage {
    let px = Int(size)
    let cg = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    cg.setFillColor(gray: 0, alpha: 1)
    cg.fill(CGRect(x: 0, y: 0, width: px, height: px))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return cg.makeImage()!
}

// MARK: - Menu bar template

/// Black K on transparent, for an NSImage marked as a template (18 x 18 pt).
func drawMenuBarIcon(pixels: Int) -> NSBitmapImageRep {
    let rep = newRep(pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let size = CGFloat(pixels)
    let unit = size * 0.88 / 30                     // the K is 30 units tall: ~1 pt of air at 18 pt
    let kWidth: CGFloat = 46.5 - 18
    let origin = CGPoint(x: (size - kWidth * unit) / 2 - 18 * unit,
                         y: (size - 30 * unit) / 2 - 17 * unit)
    NSColor.black.setFill()
    kPath(origin: origin, unit: unit, height: size).fill()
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
