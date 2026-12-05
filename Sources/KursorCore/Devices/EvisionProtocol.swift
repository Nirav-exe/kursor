import Foundation

/// Lighting protocol of the Evision VS11K09A controller used in the EvoFox Ronin wired keyboards
/// (USB 0x320F:0x5055).
///
/// Ported from the MIT-licensed reverse-engineering work in
/// https://github.com/sumitraj-saroj/evofox-ronin (evofox_ronin/protocol.py).
///
/// Every command is one 64-byte report on report ID 0x04:
/// `[0x04, checksumLo, checksumHi, command, length, offsetLo, offsetHi, 0x00, payload…]`
/// where the checksum is the 16-bit sum of bytes 3…63.
/// A lighting change is a transaction: begin (0x01), write chunk (0x06), commit (0x02),
/// and the keyboard answers each with a report whose byte 3 repeats the command.
public enum EvisionProtocol {
    public static let reportID: UInt8 = 0x04
    public static let packetSize = 64

    public enum Command: UInt8, Sendable {
        case begin = 0x01
        case commit = 0x02
        case readCapabilities = 0x03
        case readChunk = 0x05
        case writeChunk = 0x06
        /// Live per-key colours, held in RAM (nothing is written to the keyboard's memory).
        case directColors = 0x12
        /// Leaves live colours; the keyboard goes back to its stored effect.
        case endDirect = 0x13
    }

    /// Onboard lighting effects (firmware register IDs).
    public enum Mode: UInt8, CaseIterable, Sendable {
        case wave = 1, cloud = 2, vortex = 3, spectrum = 4, breathing = 5, staticColor = 6
        case reactive = 7, ripples = 8, traverse = 9, stars = 10, fireworks = 11, roll = 12
        case waveBar = 13, cartoon = 14, rain = 15, scanLine = 16, surmount = 17, speedPulse = 18
        case custom = 19, off = 20

        public var displayName: String {
            switch self {
            case .wave: return "Wave"
            case .cloud: return "Cloud"
            case .vortex: return "Vortex"
            case .spectrum: return "Spectrum"
            case .breathing: return "Breathing"
            case .staticColor: return "Static"
            case .reactive: return "Reactive"
            case .ripples: return "Ripples"
            case .traverse: return "Traverse"
            case .stars: return "Stars"
            case .fireworks: return "Fireworks"
            case .roll: return "Roll"
            case .waveBar: return "Wave bar"
            case .cartoon: return "Cartoon"
            case .rain: return "Rain"
            case .scanLine: return "Scan line"
            case .surmount: return "Surmount"
            case .speedPulse: return "Speed pulse"
            case .custom: return "Custom"
            case .off: return "Off"
            }
        }
    }

    public struct Lighting: Equatable, Sendable {
        public var mode: Mode
        /// 0 (dim) to 4 (brightest)
        public var brightness: Int
        /// 0 (slow) to 4 (fast)
        public var speed: Int
        /// nil = rainbow colours, otherwise one colour
        public var color: RGBColor?

        public init(mode: Mode, brightness: Int = 3, speed: Int = 2, color: RGBColor? = nil) {
            self.mode = mode
            self.brightness = brightness
            self.speed = speed
            self.color = color
        }
    }

    /// Size of the lighting block in each onboard profile.
    static let lightingChunkLength: UInt8 = 0x15
    /// The firmware clamps colour channels to this value.
    static let maxChannel: UInt8 = 0xF7

    public static func checksum(_ packet: [UInt8]) -> UInt16 {
        UInt16(truncatingIfNeeded: packet[3..<packetSize].reduce(0) { $0 + Int($1) })
    }

    static func packet(_ command: Command, length: UInt8 = 0, offset: UInt16 = 0, payload: [UInt8] = []) -> [UInt8] {
        var p = [UInt8](repeating: 0, count: packetSize)
        p[0] = reportID
        p[3] = command.rawValue
        p[4] = length
        p[5] = UInt8(offset & 0xFF)
        p[6] = UInt8(offset >> 8)
        for (i, byte) in payload.prefix(packetSize - 8).enumerated() { p[8 + i] = byte }
        let sum = checksum(p)
        p[1] = UInt8(sum & 0xFF)
        p[2] = UInt8(sum >> 8)
        return p
    }

    public static func begin() -> [UInt8] { packet(.begin) }
    public static func commit() -> [UInt8] { packet(.commit) }

    public static func readLighting(profile: Int = 0) -> [UInt8] {
        packet(.readChunk, length: lightingChunkLength, offset: UInt16(profile * 0x40))
    }

    public static func writeLighting(_ lighting: Lighting, profile: Int = 0) -> [UInt8] {
        let color = lighting.color ?? RGBColor(red: 255, green: 0, blue: 0)
        var payload = [UInt8](repeating: 0, count: Int(lightingChunkLength))
        payload[0] = UInt8(clamping: profile)
        payload[1] = lighting.mode.rawValue
        payload[2] = UInt8(clamping: min(max(lighting.brightness, 0), 4))
        payload[3] = UInt8(clamping: 4 - min(max(lighting.speed, 0), 4))   // firmware stores speed inverted
        payload[4] = 0
        payload[5] = lighting.color == nil ? 1 : 0
        payload[6] = min(color.red, maxChannel)
        payload[7] = min(color.green, maxChannel)
        payload[8] = min(color.blue, maxChannel)
        payload[9] = 8          // factory default rate flag
        payload[20] = 0xFF      // factory default key mask
        return packet(.writeChunk, length: lightingChunkLength, offset: UInt16(profile * 0x40), payload: payload)
    }

    /// Decodes the lighting block from a read-chunk reply.
    public static func parseLighting(reply: [UInt8]) -> Lighting? {
        guard reply.count >= 8 + Int(lightingChunkLength), reply[0] == reportID,
              reply[3] == Command.readChunk.rawValue else { return nil }
        let p = Array(reply[8..<(8 + Int(lightingChunkLength))])
        guard let mode = Mode(rawValue: p[1]) else { return nil }
        let color = p[5] == 1 ? nil : RGBColor(red: p[6], green: p[7], blue: p[8])
        return Lighting(mode: mode, brightness: Int(p[2]), speed: 4 - Int(min(p[3], 4)), color: color)
    }

    // MARK: Direct (live) per-key colour
    //
    // Command facts from OpenRGB's EVisionV2 controller notes (which lists 320F:5055):
    // read capabilities (0x03) answers AA 55 … with the colour-map size at byte 5;
    // 0x12 writes 3 bytes (R, G, B) per LED index at offset index × 3, up to 56 bytes a packet;
    // the keyboard leaves live mode about a second after the last 0x12 unless it is refreshed,
    // and 0x13 ends live mode. LED index = column × 8 + row (rows 0…5, top to bottom);
    // index 6 is never a key, so a 1-byte write there keeps live mode alive.

    public static let directChunk = packetSize - 8
    public static let rowsPerColumn = 8
    public static let keyRows = 6
    static let blankIndex = 6

    public static func readCapabilities() -> [UInt8] { packet(.readCapabilities, length: 7) }

    /// The size of the colour map (number of LED indexes), or nil if the reply is not valid.
    public static func parseCapabilities(reply: [UInt8]) -> Int? {
        guard reply.count >= 15, reply[0] == reportID, reply[3] == Command.readCapabilities.rawValue,
              reply[8] == 0xAA, reply[9] == 0x55, reply[13] > 0 else { return nil }
        return Int(reply[13])
    }

    public static func ledIndex(column: Int, row: Int) -> Int { column * rowsPerColumn + row }

    /// Packets that set every LED: `colors[i]` is LED index i (missing ones are off).
    public static func directColorPackets(_ colors: [RGBColor], mapSize: Int) -> [[UInt8]] {
        var bytes = [UInt8](repeating: 0, count: mapSize * 3)
        for (i, c) in colors.prefix(mapSize).enumerated() {
            bytes[i * 3] = c.red; bytes[i * 3 + 1] = c.green; bytes[i * 3 + 2] = c.blue
        }
        return stride(from: 0, to: bytes.count, by: directChunk).map { start in
            let chunk = Array(bytes[start..<min(start + directChunk, bytes.count)])
            return packet(.directColors, length: UInt8(chunk.count), offset: UInt16(start), payload: chunk)
        }
    }

    /// Keeps live mode on without changing any key.
    public static func directKeepAlive() -> [UInt8] {
        packet(.directColors, length: 1, offset: UInt16(blankIndex * 3), payload: [0])
    }

    public static func endDirect() -> [UInt8] { packet(.endDirect) }

    /// True when `reply` acknowledges `command`.
    public static func isAck(_ reply: [UInt8], for command: UInt8) -> Bool {
        reply.count >= 4 && reply[0] == reportID && reply[3] == command
    }
}
