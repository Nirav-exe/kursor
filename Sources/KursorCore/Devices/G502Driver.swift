import Foundation

/// Logitech G502 (wired) over HID++ 2.0.
public final class G502Driver: DeviceDriver, @unchecked Sendable {
    public let kind: DeviceKind = .mouse
    public let displayName: String
    public let channel: HIDPPChannel

    public init(device: HIDDevice) throws {
        self.channel = try HIDPPChannel(device: device)
        self.displayName = KnownDevices.g502ProductIDs[device.productID] ?? device.product
    }

    /// Finds the plugged-in G502, or returns nil. Retries the open once, after a second,
    /// if it fails the way it does right after the mouse is plugged in.
    public static func connect(retryDelay: TimeInterval = 1.0) throws -> G502Driver? {
        guard let device = DeviceFinder.g502() else { return nil }
        do {
            return try G502Driver(device: device)
        } catch let error as HIDError where error.isTransientOpenFailure {
            Thread.sleep(forTimeInterval: retryDelay)
            guard let again = DeviceFinder.g502() else { return nil }
            return try G502Driver(device: again)
        }
    }

    /// Puts the mouse in host mode so DPI changes from Kursor stick.
    /// Safe to call repeatedly; does nothing on mice without onboard profiles.
    public func takeHostControl() throws {
        guard let onboard = try OnboardProfiles(channel: channel) else { return }
        if try onboard.mode() != .host { try onboard.setMode(.host) }
    }

    /// Gives control back to the profiles stored on the mouse.
    public func releaseHostControl() throws {
        try OnboardProfiles(channel: channel)?.setMode(.onboard)
    }

    public func currentDPI() throws -> Int {
        try AdjustableDPI(channel: channel).dpi().current
    }

    public func dpiCapability() throws -> DPICapability {
        try AdjustableDPI(channel: channel).capability()
    }

    /// Sets DPI, snapped to a value the sensor accepts. Returns the value actually set.
    @discardableResult
    public func setDPI(_ requested: Int) throws -> Int {
        let feature = try AdjustableDPI(channel: channel)
        let value = try feature.capability().clamp(requested)
        try takeHostControl()
        try feature.setDPI(value)
        return value
    }

    // MARK: Lighting (HID++ 0x8070, confirmed on the G502 HERO)

    public func lightingZones() throws -> [ColorLEDEffects.Zone] {
        try ColorLEDEffects(channel: channel).zones()
    }

    /// The effect IDs each zone supports, in the order setZoneEffect indexes them.
    public func lightingEffectIDs(zone: UInt8) throws -> [UInt16] {
        try ColorLEDEffects(channel: channel).effectIDs(zone: zone)
    }

    /// Sets the same effect on every light zone (logo and DPI strip).
    /// The DPI strip takes the colour too; how many of its LEDs light still shows the DPI level.
    public func setLighting(_ effect: ColorLEDEffects.Effect) throws {
        let leds = try ColorLEDEffects(channel: channel)
        try takeHostControl()
        try leds.setSoftwareControl(true)
        for zone in try leds.zones() {
            try leds.set(effect, zone: zone.index)
        }
    }

    /// Live colour for sound-reactive lighting. Call `prepareLiveLighting()` once, then
    /// `showLive(_:)` for each frame.
    public func prepareLiveLighting() throws {
        let leds = try ColorLEDEffects(channel: channel)
        try takeHostControl()
        try leds.setSoftwareControl(true)
        liveTargets = (leds, try leds.fixedColorTargets())
    }

    public func showLive(_ color: RGBColor) throws {
        if liveTargets == nil { try prepareLiveLighting() }
        guard let (leds, targets) = liveTargets else { return }
        for target in targets { try leds.setFixed(color, zone: target.zone, effectIndex: target.effectIndex) }
    }

    private var liveTargets: (ColorLEDEffects, [(zone: UInt8, effectIndex: UInt8)])?

    /// Converts a profile's mouse lighting to a G502 effect.
    /// "Match keyboard" follows the keyboard's colour, or a colour cycle for animated keyboard effects.
    public static func effect(for mouse: MouseSettings, keyboard: KeyboardSettings) -> ColorLEDEffects.Effect {
        let intensity = Int((min(max(keyboard.brightness, 0.05), 1) * 100).rounded())
        switch mouse.lighting {
        case .off: return .off
        case .staticColor(let color): return .fixed(color)
        case .breathing(let color): return .breathing(color)
        case .colorCycle: return .cycle()
        case .matchKeyboard:
            switch keyboard.lighting {
            case .off: return .off
            case .staticColor(let color): return .fixed(color)
            case .wave, .onboardEffect, .soundReactive: return .cycle(intensity: intensity)
            }
        }
    }

    public func apply(_ profile: Profile) throws {
        let mouse = profile.mouse
        if let dpi = mouse.activeDPI { try setDPI(dpi) }
        try setLighting(Self.effect(for: mouse, keyboard: profile.keyboard))
        // Button mapping and macros come in a later milestone.
    }
}
