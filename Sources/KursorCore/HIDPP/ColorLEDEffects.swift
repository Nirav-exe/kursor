import Foundation

/// HID++ feature 0x8070, COLOR_LED_EFFECTS (the G502 HERO's logo and DPI-strip lights).
///
/// Byte layout follows libratbag (src/hidpp20.c, hidpp20_color_led_effects_set_zone_effect):
/// setZoneEffect = function 3, params `[zone, mode, effect bytes × 10, persist]`.
public struct ColorLEDEffects: Sendable {
    public enum Effect: Equatable, Sendable {
        case off
        case fixed(RGBColor)
        /// One colour fading in and out. Period in milliseconds, intensity 1...100.
        case breathing(RGBColor, periodMs: Int = 4000, intensity: Int = 100)
        /// Rainbow colour cycle. Period in milliseconds, intensity 1...100.
        case cycle(periodMs: Int = 10000, intensity: Int = 100)

        var mode: UInt8 {
            switch self {
            case .off: return 0x00
            case .fixed: return 0x01
            case .cycle: return 0x03
            case .breathing: return 0x0A
            }
        }
    }

    public struct Zone: Equatable, Sendable {
        public var index: UInt8
        /// 1 primary (DPI strip), 2 logo, others per libratbag's hidpp20_color_led_location.
        public var location: UInt16
        public var effectCount: UInt8

        public var name: String {
            switch location {
            case 1: return "Primary"
            case 2: return "Logo"
            case 3: return "Left"
            case 4: return "Right"
            default: return "Zone \(index)"
            }
        }
    }

    let channel: HIDPPChannel
    let index: UInt8

    public init(channel: HIDPPChannel) throws {
        self.channel = channel
        self.index = try channel.requireFeature(.colorLEDEffects)
    }

    public func zones() throws -> [Zone] {
        guard let count = try channel.call(featureIndex: index, function: 0x0).first else { throw HIDPPError.badReply }
        return try (0..<count).map { i in
            let reply = try channel.call(featureIndex: index, function: 0x1, params: [i])
            guard reply.count >= 4 else { throw HIDPPError.badReply }
            return Zone(index: i, location: UInt16(reply[1]) << 8 | UInt16(reply[2]), effectCount: reply[3])
        }
    }

    /// `persist: false` changes the lights in RAM only. Kursor re-applies the active profile
    /// whenever the mouse connects, so it never needs to write the mouse's flash memory.
    public func set(_ effect: Effect, zone: UInt8, persist: Bool = false) throws {
        var params = Self.setZoneEffectParams(zone: zone, effect: effect, persist: persist)
        // setZoneEffect takes the effect's index in the zone's effect list, not its effect ID
        // (on the G502 HERO, breathing is ID 0x0A but sits at a lower index).
        guard let effectIndex = try effectIDs(zone: zone).firstIndex(of: UInt16(effect.mode)) else {
            throw HIDPPError.badReply
        }
        params[1] = UInt8(effectIndex)
        try channel.call(featureIndex: index, function: 0x3, params: params)
    }

    /// For fast, repeated colour changes (sound-reactive lighting): each zone and the index of
    /// its fixed-colour effect, looked up once so each frame is a single call per zone.
    public func fixedColorTargets() throws -> [(zone: UInt8, effectIndex: UInt8)] {
        try zones().compactMap { zone in
            guard let i = try effectIDs(zone: zone.index).firstIndex(of: UInt16(Effect.fixed(.white).mode))
            else { return nil }
            return (zone.index, UInt8(i))
        }
    }

    /// One frame of live colour, using a target from `fixedColorTargets()`. RAM only.
    public func setFixed(_ color: RGBColor, zone: UInt8, effectIndex: UInt8) throws {
        var params = Self.setZoneEffectParams(zone: zone, effect: .fixed(color), persist: false)
        params[1] = effectIndex
        try channel.call(featureIndex: index, function: 0x3, params: params)
    }

    /// Hands the lights to software (on) or back to the mouse's firmware (off).
    /// setSWControl = function 8; changes RAM only. Read back with function 7.
    public func setSoftwareControl(_ on: Bool) throws {
        try channel.call(featureIndex: index, function: 0x8, params: Self.setSoftwareControlParams(on))
    }

    /// Pure, so it is unit-tested. Verified on the G502 HERO: `01` turns software control on.
    public static func setSoftwareControlParams(_ on: Bool) -> [UInt8] {
        [on ? 0x01 : 0x00]
    }

    /// The effect IDs a zone supports, in effect-index order (getZoneEffectInfo, function 2).
    public func effectIDs(zone: UInt8) throws -> [UInt16] {
        let count = try zones().first { $0.index == zone }?.effectCount ?? 0
        return try (0..<count).map { i in
            let reply = try channel.call(featureIndex: index, function: 0x2, params: [zone, i])
            guard reply.count >= 4 else { throw HIDPPError.badReply }
            return UInt16(reply[2]) << 8 | UInt16(reply[3])
        }
    }

    /// Builds the 13 parameter bytes of setZoneEffect. Pure, so it is unit-tested.
    public static func setZoneEffectParams(zone: UInt8, effect: Effect, persist: Bool) -> [UInt8] {
        func intensityByte(_ value: Int) -> UInt8 {
            value >= 100 ? 0 : UInt8(clamping: max(value, 1))   // 0 means 100 %
        }
        func be16(_ value: Int) -> [UInt8] {
            let v = UInt16(clamping: value)
            return [UInt8(v >> 8), UInt8(v & 0xFF)]
        }

        var led = [UInt8](repeating: 0, count: 11)
        led[0] = effect.mode
        switch effect {
        case .off:
            break
        case .fixed(let c):
            led[1] = c.red; led[2] = c.green; led[3] = c.blue
            led[4] = 0
        case .breathing(let c, let period, let intensity):
            led[1] = c.red; led[2] = c.green; led[3] = c.blue
            led.replaceSubrange(4...5, with: be16(period))
            led[6] = 0                       // default waveform
            led[7] = intensityByte(intensity)
        case .cycle(let period, let intensity):
            led.replaceSubrange(6...7, with: be16(period))
            led[8] = intensityByte(intensity)
        }
        return [zone] + led + [persist ? 1 : 0]
    }
}
