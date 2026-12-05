import Foundation

/// Turns sound into per-key colours for the keyboard's live mode.
///
/// Spectrum: an equaliser. Columns run from bass (left) to treble (right); each column's bar
/// rises and falls with its band, green at the bottom to red at the top, with a white "note"
/// that marks the recent peak and drifts back down. The bottom row flashes on each beat.
/// Pulse: every key one colour, brightness following the volume.
/// Ripple: each beat sends a ring of colour outward from the middle of the keyboard.
public struct KeyboardVisualizer: Sendable {
    public let mapSize: Int
    public let columns: Int
    public var style: SoundStyle
    /// 0...1
    public var brightness: Double
    private var engine: SoundLightingEngine
    private var notes: [Float]
    private var ripples: [(radius: Float, hue: Double)] = []
    private var hue: Double = 0.5

    public static let rows = EvisionProtocol.keyRows

    public init(mapSize: Int, style: SoundStyle, brightness: Double = 1) {
        self.mapSize = mapSize
        self.columns = max(1, mapSize / EvisionProtocol.rowsPerColumn)
        self.style = style
        self.brightness = brightness
        self.engine = SoundLightingEngine(style: style, brightness: brightness)
        self.notes = [Float](repeating: 0, count: columns)
    }

    /// Bar height (0...rows) for each column from the fine spectrum, low bands on the left.
    public static func heights(spectrum: [Float], columns: Int) -> [Float] {
        guard !spectrum.isEmpty else { return [Float](repeating: 0, count: columns) }
        return (0..<columns).map { c in
            let position = columns == 1 ? 0 : Float(c) / Float(columns - 1) * Float(spectrum.count - 1)
            let i = Int(position), f = position - Float(i)
            let next = min(i + 1, spectrum.count - 1)
            let value = spectrum[i] * (1 - f) + spectrum[next] * f
            return min(max(value, 0), 1) * Float(rows)
        }
    }

    /// One frame: `result[i]` is the colour of LED index i.
    public mutating func frame(_ levels: SoundLevels) -> [RGBColor] {
        engine.style = style
        engine.brightness = brightness
        let scale = Float(min(max(brightness, 0.05), 1))
        var colors = [RGBColor](repeating: RGBColor(red: 0, green: 0, blue: 0), count: mapSize)
        func set(_ column: Int, _ row: Int, _ color: RGBColor) {
            let i = EvisionProtocol.ledIndex(column: column, row: row)
            if column >= 0, column < columns, row >= 0, row < Self.rows, i < mapSize { colors[i] = color }
        }

        switch style {
        case .spectrum:
            let heights = Self.heights(spectrum: levels.spectrum, columns: columns)
            for c in 0..<columns {
                let h = heights[c]
                // Notes jump up with the bar and fall back slowly.
                notes[c] = h >= notes[c] ? h : max(0, notes[c] - 0.12)
                for level in 0..<Self.rows {           // level 0 is the bottom row
                    let row = Self.rows - 1 - level
                    let fill = min(max(h - Float(level), 0), 1)
                    guard fill > 0.15 else {
                        // A faint bottom row, so the keyboard never looks switched off between songs.
                        if level == 0 { set(c, row, SoundLightingEngine.hsv(0.33, 1, 0.06 * scale)) }
                        continue
                    }
                    // Green at the bottom, through yellow, to red at the top.
                    let barHue = 0.33 * (1 - Double(level) / Double(Self.rows - 1))
                    set(c, row, SoundLightingEngine.hsv(barHue, 1, fill * scale))
                }
                let noteLevel = min(Int(notes[c].rounded(.up)), Self.rows) - 1
                if noteLevel >= 0, notes[c] > h + 0.5 {
                    set(c, Self.rows - 1 - noteLevel, SoundLightingEngine.hsv(0, 0, scale))
                }
                if levels.beat {
                    set(c, Self.rows - 1, SoundLightingEngine.hsv(0.9, 0.35, scale))
                }
            }
        case .pulse:
            let color = engine.color(for: levels)
            for c in 0..<columns { for r in 0..<Self.rows { set(c, r, color) } }
        case .ripple:
            if levels.beat {
                hue = (hue + 0.13).truncatingRemainder(dividingBy: 1)
                ripples.append((0, hue))
            }
            let centre = Float(columns - 1) / 2
            let base = SoundLightingEngine.hsv(hue, 0.9, max(SoundLightingEngine.floor, levels.loudness * 0.25) * scale)
            for c in 0..<columns {
                for r in 0..<Self.rows {
                    let dx = Float(c) - centre, dy = (Float(r) - 2.5) * 1.6
                    let distance = (dx * dx + dy * dy).squareRoot()
                    var color = base
                    for ripple in ripples where abs(distance - ripple.radius) < 1.2 {
                        let strength = (1 - abs(distance - ripple.radius) / 1.2) * max(0, 1 - ripple.radius / centre)
                        color = SoundLightingEngine.hsv(ripple.hue, 0.85, max(strength, 0.1) * scale)
                    }
                    set(c, r, color)
                }
            }
            ripples = ripples.map { ($0.radius + 0.6, $0.hue) }.filter { $0.radius < centre + 2 }
        }
        return colors
    }
}
