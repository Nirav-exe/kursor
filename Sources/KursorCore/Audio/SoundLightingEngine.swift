import Foundation

/// Picks a light colour for each `SoundLevels` frame, in one of the three sound styles.
public struct SoundLightingEngine: Sendable {
    public var style: SoundStyle
    /// 0...1, the profile's brightness.
    public var brightness: Double
    private(set) var hue: Double = 0.47
    private(set) var glow: Float = 0

    public init(style: SoundStyle, brightness: Double = 1) {
        self.style = style
        self.brightness = brightness
    }

    /// Lowest brightness, so the lights never go fully dark between notes.
    static let floor: Float = 0.06

    public mutating func color(for levels: SoundLevels) -> RGBColor {
        let scale = Float(min(max(brightness, 0.05), 1))
        switch style {
        case .pulse:
            // One colour that slowly drifts, brightness following the volume, full on each beat.
            hue = (hue + 0.0008).truncatingRemainder(dividingBy: 1)
            let value = levels.beat ? 1 : max(Self.floor, levels.loudness)
            return Self.hsv(hue, 0.85, value * scale)
        case .spectrum:
            // Bass is red, mids green, treble blue, mixed by how loud each is.
            let channels = [levels.bass, levels.mid * 0.8, levels.treble]
            let top = channels.max() ?? 0
            guard top > 0.01 else { return Self.hsv(hue, 0.85, Self.floor * scale) }
            let value = max(Self.floor, max(levels.loudness, top)) * scale
            return RGBColor(red: Self.byte(channels[0] / top * value),
                            green: Self.byte(channels[1] / top * value),
                            blue: Self.byte(channels[2] / top * value))
        case .ripple:
            // Each beat jumps to a new colour at full brightness, which then fades.
            if levels.beat {
                hue = (hue + 0.13).truncatingRemainder(dividingBy: 1)
                glow = 1
            } else {
                glow *= 0.88
            }
            return Self.hsv(hue, 0.9, max(Self.floor, glow) * scale)
        }
    }

    static func byte(_ value: Float) -> UInt8 { UInt8(clamping: Int((min(max(value, 0), 1) * 255).rounded())) }

    static func hsv(_ h: Double, _ s: Float, _ v: Float) -> RGBColor {
        let sector = (h.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1) * 6
        let i = Int(sector) % 6
        let f = Float(sector - Double(Int(sector)))
        let p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
        let (r, g, b): (Float, Float, Float)
        switch i {
        case 0: (r, g, b) = (v, t, p)
        case 1: (r, g, b) = (q, v, p)
        case 2: (r, g, b) = (p, v, t)
        case 3: (r, g, b) = (p, q, v)
        case 4: (r, g, b) = (t, p, v)
        default: (r, g, b) = (v, p, q)
        }
        return RGBColor(red: byte(r), green: byte(g), blue: byte(b))
    }
}
