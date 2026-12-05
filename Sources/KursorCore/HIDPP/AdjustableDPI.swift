import Foundation

/// What a sensor supports: either a fixed list of DPI values or a range with a step.
public enum DPICapability: Equatable, Sendable {
    case list([Int])
    case range(min: Int, max: Int, step: Int)

    public var minimum: Int {
        switch self {
        case .list(let values): return values.min() ?? 0
        case .range(let min, _, _): return min
        }
    }

    public var maximum: Int {
        switch self {
        case .list(let values): return values.max() ?? 0
        case .range(_, let max, _): return max
        }
    }

    /// Snaps a requested value to the nearest one the sensor accepts.
    public func clamp(_ dpi: Int) -> Int {
        switch self {
        case .list(let values):
            return values.min { abs($0 - dpi) < abs($1 - dpi) } ?? dpi
        case .range(let min, let max, let step):
            let bounded = Swift.min(Swift.max(dpi, min), max)
            guard step > 0 else { return bounded }
            let steps = Int((Double(bounded - min) / Double(step)).rounded())
            return Swift.min(min + steps * step, max)
        }
    }

    /// Parses the payload of ADJUSTABLE_DPI (0x2201) function 1, getSensorDpiList.
    ///
    /// Payload: `[sensorIndex, (hi, lo)…]`, big-endian 16-bit words, ending with 0x0000.
    /// A word ≥ 0xE000 is a step: `word - 0xE000` between the values before and after it.
    public static func parse(sensorDPIList payload: [UInt8]) -> DPICapability? {
        var words: [Int] = []
        var i = 1
        while i + 1 < payload.count {
            let word = Int(payload[i]) << 8 | Int(payload[i + 1])
            if word == 0 { break }
            words.append(word)
            i += 2
        }
        guard !words.isEmpty else { return nil }

        if let stepPosition = words.firstIndex(where: { $0 >= 0xE000 }),
           stepPosition > 0, stepPosition + 1 < words.count {
            return .range(min: words[stepPosition - 1],
                          max: words[stepPosition + 1],
                          step: words[stepPosition] - 0xE000)
        }
        return .list(words.filter { $0 < 0xE000 })
    }
}

/// HID++ feature 0x2201, ADJUSTABLE_DPI.
public struct AdjustableDPI: Sendable {
    let channel: HIDPPChannel
    let index: UInt8

    public init(channel: HIDPPChannel) throws {
        self.channel = channel
        self.index = try channel.requireFeature(.adjustableDPI)
    }

    public func sensorCount() throws -> Int {
        Int(try channel.call(featureIndex: index, function: 0x0).first ?? 0)
    }

    public func capability(sensor: UInt8 = 0) throws -> DPICapability {
        let reply = try channel.call(featureIndex: index, function: 0x1, params: [sensor])
        guard let capability = DPICapability.parse(sensorDPIList: reply) else { throw HIDPPError.badReply }
        return capability
    }

    /// Current and default DPI.
    public func dpi(sensor: UInt8 = 0) throws -> (current: Int, defaultValue: Int) {
        let reply = try channel.call(featureIndex: index, function: 0x2, params: [sensor])
        guard reply.count >= 3 else { throw HIDPPError.badReply }
        let current = Int(reply[1]) << 8 | Int(reply[2])
        let defaultValue = reply.count >= 5 ? Int(reply[3]) << 8 | Int(reply[4]) : 0
        return (current, defaultValue)
    }

    public func setDPI(_ dpi: Int, sensor: UInt8 = 0) throws {
        let value = UInt16(clamping: dpi)
        try channel.call(featureIndex: index, function: 0x3,
                         params: [sensor, UInt8(value >> 8), UInt8(value & 0xFF)])
    }
}

/// HID++ feature 0x8100, ONBOARD_PROFILES. Only the mode switch is used for now.
///
/// In onboard mode the mouse follows the profile stored in its memory and may ignore
/// or overwrite host changes. Host mode lets Kursor control DPI and lights directly.
public struct OnboardProfiles: Sendable {
    public enum Mode: UInt8, Sendable { case onboard = 1, host = 2 }

    let channel: HIDPPChannel
    let index: UInt8

    public init?(channel: HIDPPChannel) throws {
        guard let index = try channel.featureIndex(of: HIDPPFeature.onboardProfiles.rawValue) else { return nil }
        self.channel = channel
        self.index = index
    }

    public func mode() throws -> Mode? {
        let reply = try channel.call(featureIndex: index, function: 0x2)
        return reply.first.flatMap(Mode.init(rawValue:))
    }

    public func setMode(_ mode: Mode) throws {
        try channel.call(featureIndex: index, function: 0x1, params: [mode.rawValue])
    }
}

extension DPICapability {
    /// Round values people actually use, up to 25 600.
    static let commonDPIs = [100, 200, 400, 600, 800, 1000, 1200, 1600, 2000, 2400, 3200, 4000,
                             4800, 6400, 8000, 10000, 12000, 16000, 20000, 25600]

    /// A ready-made scale for this sensor: the common values it supports, its own minimum and
    /// maximum, and in-between values wherever a gap is more than 2x (so a high maximum still
    /// gets mid steps). Sorted, no duplicates, every value one the sensor accepts.
    public var presets: [Int] {
        var values = Set(Self.commonDPIs.filter { $0 >= minimum && $0 <= maximum }.map(clamp))
        if case .list(let list) = self { values.formUnion(list) }
        values.insert(minimum)
        values.insert(maximum)
        var sorted = values.sorted()
        var i = 0
        while i + 1 < sorted.count {
            if sorted[i + 1] > sorted[i] * 2 {
                let mid = clamp((sorted[i] + sorted[i + 1]) / 2)
                if mid > sorted[i] && mid < sorted[i + 1] { sorted.insert(mid, at: i + 1); continue }
            }
            i += 1
        }
        return sorted
    }

    /// The G502 HERO's range, used before the mouse has been read.
    public static let g502Hero = DPICapability.range(min: 100, max: 25600, step: 50)

    /// The DPI for a newly added level: the next preset above the last level, or, at the top,
    /// the highest preset not already used, so a new level never copies an existing one.
    public func newLevel(after levels: [Int]) -> Int {
        let options = presets
        guard let last = levels.last else { return options.first { $0 >= 800 } ?? options.first ?? 800 }
        if let above = options.first(where: { $0 > last && !levels.contains($0) }) { return above }
        return options.last { !levels.contains($0) } ?? last
    }
}
