// Renders Kursor's app icon from Resources/icon/AppIcon.svg and builds Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift         (run from the repository root)
//        swift scripts/make-icon.swift --dev   Kursor Dev's icon, Resources/AppIconDev.icns:
//                                              the same artwork on an orange tile with a DEV badge
//
// The design lives in the SVG (a K made of a "|" keycap bar with RGB stripes and a "<"
// mouse-pointer arrowhead, on a blue tile); this script only rasterises it at every size.
import AppKit

let root = FileManager.default.currentDirectoryPath
let svgURL = URL(fileURLWithPath: "\(root)/Resources/icon/AppIcon.svg")
let dev = CommandLine.arguments.contains("--dev")
let iconName = dev ? "AppIconDev" : "AppIcon"
guard var source = try? String(contentsOf: svgURL, encoding: .utf8) else { fatalError("Cannot load \(svgURL.path)") }
if dev {
    for (blue, orange) in [("#5B9BFF", "#FFB347"), ("#2B4FE6", "#E8590C"), ("#0E1A8A", "#7A2600")] {
        guard source.contains(blue) else { fatalError("The icon no longer uses \(blue)") }
        source = source.replacingOccurrences(of: blue, with: orange)
    }
}
guard let svg = NSImage(data: Data(source.utf8)) else { fatalError("Cannot read \(svgURL.path)") }

/// A navy "DEV" plate across the foot of the icon, in the SVG's 1024-unit space.
func drawBadge(_ px: Int) {
    let s = CGFloat(px) / 1024
    let plate = NSRect(x: 232 * s, y: 60 * s, width: 560 * s, height: 250 * s)
    NSColor(srgbRed: 0x15 / 255, green: 0x1A / 255, blue: 0x3D / 255, alpha: 1).setFill()
    NSBezierPath(roundedRect: plate, xRadius: 80 * s, yRadius: 80 * s).fill()
    let text = NSAttributedString(string: "DEV", attributes: [
        .font: NSFont.systemFont(ofSize: 210 * s, weight: .black), .foregroundColor: NSColor.white,
    ])
    let size = text.size()
    text.draw(at: NSPoint(x: plate.midX - size.width / 2, y: plate.midY - size.height / 2))
}

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: px, height: px)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    svg.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
    if dev { drawBadge(px) }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try render(base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try render(base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
if !dev { try render(1024).write(to: URL(fileURLWithPath: "\(root)/docs/screenshots/app-icon.png")) }

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", "\(root)/Resources/\(iconName).icns"]
try task.run()
task.waitUntilExit()
guard task.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote Resources/\(iconName).icns\(dev ? "" : " and docs/screenshots/app-icon.png")")
