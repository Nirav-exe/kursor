import Foundation
import IOKit.hid

/// Any keyboard, mouse or other device that supports Dynamic Lighting (HID LampArray).
///
/// Colours are sent live and kept in the device's memory only. When Kursor lets go
/// (`close()`, or the driver is released), the device goes back to its own lighting.
public final class LampArrayDriver: DeviceDriver, @unchecked Sendable {
    public let kind: DeviceKind
    public let displayName: String
    public let device: HIDDevice
    public let codec: LampArrayProtocol
    public let attributes: LampArrayProtocol.Attributes
    public let lamps: [LampArrayProtocol.Lamp]

    private let lock = NSLock()
    private var hasControl = false

    /// Every connected interface that declares a LampArray collection. Listing needs no permission.
    public static func findAll() -> [HIDDevice] {
        HIDEnumerator.devices(matching: [
            kIOHIDDeviceUsagePageKey: Int(LampArrayProtocol.usagePage),
            kIOHIDDeviceUsageKey: Int(LampArrayProtocol.Usage.lampArray),
        ])
    }

    /// Picks a Dynamic Lighting keyboard and mouse, keeping drivers that are already open
    /// (re-opening would hand the lights back to the device and re-read every lamp).
    /// Pass `needKeyboard: false` when a natively supported keyboard is connected, and the same for the mouse.
    public static func connect(keeping current: [LampArrayDriver], needKeyboard: Bool, needMouse: Bool)
        -> (keyboard: LampArrayDriver?, mouse: LampArrayDriver?) {
        guard needKeyboard || needMouse else { return (nil, nil) }
        func key(_ device: HIDDevice) -> String { "\(device.vendorID):\(device.productID):\(device.locationID)" }
        let present = findAll()
        let presentKeys = Set(present.map(key))
        var drivers = current.filter { presentKeys.contains(key($0.device)) }
        let openKeys = Set(drivers.map { key($0.device) })
        for device in present where !openKeys.contains(key(device)) {
            if let driver = try? LampArrayDriver(device: device) { drivers.append(driver) }
        }
        return (needKeyboard ? drivers.first { $0.kind == .keyboard } : nil,
                needMouse ? drivers.first { $0.kind == .mouse } : nil)
    }

    /// Opens the device and reads its layout: lamp count, then each lamp's position and colour levels.
    public init(device: HIDDevice) throws {
        let codec = try LampArrayProtocol(descriptor: HIDReportDescriptor(device.reportDescriptor))
        // LampArray uses feature reports only. If this interface also carries typing or clicks,
        // drop every input report before it is copied.
        device.acceptedReportIDs = []
        try device.open()
        let attributes = codec.parseAttributes(
            try device.getFeatureReport(reportID: codec.attributesReportID, length: codec.attributesReportLength))
        var lamps: [LampArrayProtocol.Lamp] = []
        for id in 0..<min(attributes.lampCount, 1024) {
            try device.sendFeatureReport(codec.lampRequest(lampID: id))
            var lamp = codec.parseLamp(
                try device.getFeatureReport(reportID: codec.lampResponseReportID, length: codec.lampResponseReportLength))
            lamp.id = id
            lamps.append(lamp)
        }
        self.device = device
        self.codec = codec
        self.attributes = attributes
        self.lamps = lamps
        self.kind = attributes.kind == .mouse ? .mouse : .keyboard
        self.displayName = device.product
    }

    deinit { close() }

    /// Gives the lamps back to the device's own effect and closes the connection.
    public func close() {
        lock.lock()
        if hasControl { _ = try? device.sendFeatureReport(codec.control(autonomous: true)) }
        hasControl = false
        lock.unlock()
        device.close()
    }

    // MARK: Colour

    /// Lets the device run its own lighting again.
    public func releaseControl() throws {
        lock.lock(); defer { lock.unlock() }
        try device.sendFeatureReport(codec.control(autonomous: true))
        hasControl = false
    }

    /// Sets every lamp to one colour.
    public func showSolid(_ color: RGBColor, brightness: Double = 1) throws {
        guard !lamps.isEmpty else { return }
        lock.lock(); defer { lock.unlock() }
        try takeControl()
        try device.sendFeatureReport(codec.rangeUpdate(
            first: 0, last: lamps.count - 1, color: color, brightness: brightness, levels: levels))
    }

    /// Sets each lamp to its own colour, for live effects such as the music visualiser.
    public func show(_ color: (LampArrayProtocol.Lamp) -> RGBColor, brightness: Double = 1) throws {
        guard !lamps.isEmpty else { return }
        lock.lock(); defer { lock.unlock() }
        try takeControl()
        let colors = lamps.map { (lampID: $0.id, color: color($0)) }
        for report in codec.multiUpdate(colors, brightness: brightness, levels: levels) {
            try device.sendFeatureReport(report)
        }
    }

    /// Which visualiser column each lamp belongs to, by its position from left to right.
    public func columns(count: Int) -> [Int: Int] {
        LampArrayProtocol.columns(for: lamps, count: count)
    }

    /// Each lamp's column and row (row 0 at the top), by its position.
    public func grid(columns: Int, rows: Int) -> [Int: (column: Int, row: Int)] {
        LampArrayProtocol.grid(for: lamps, columns: columns, rows: rows)
    }

    /// The shortest time between colour updates the device accepts, at least 1/25 s.
    public var frameInterval: TimeInterval {
        max(1.0 / 25, Double(attributes.minUpdateInterval) / 1_000_000)
    }

    // MARK: Profiles

    public func apply(_ profile: Profile) throws {
        switch kind {
        case .keyboard: try apply(profile.keyboard)
        case .mouse: try apply(profile.mouse, keyboard: profile.keyboard)
        }
    }

    private func apply(_ settings: KeyboardSettings) throws {
        switch settings.lighting {
        case .off: try showSolid(.off)
        case .staticColor(let color): try showSolid(color, brightness: settings.brightness)
        // The device's own effects stand in for wave and the built-in effects.
        case .wave, .onboardEffect: try releaseControl()
        // Music lighting draws live frames; start dark until the first one arrives.
        case .soundReactive: try showSolid(.off)
        }
    }

    private func apply(_ settings: MouseSettings, keyboard: KeyboardSettings) throws {
        switch settings.lighting {
        case .off: try showSolid(.off)
        case .staticColor(let color), .breathing(let color): try showSolid(color)
        case .colorCycle: try releaseControl()
        case .matchKeyboard: try apply(keyboard)
        }
    }

    // MARK: Helpers

    /// The first lamp's colour levels. Devices use the same levels for every lamp in practice.
    private var levels: LampArrayProtocol.Levels { lamps.first?.levels ?? .standard }

    private func takeControl() throws {
        guard !hasControl else { return }
        try device.sendFeatureReport(codec.control(autonomous: false))
        hasControl = true
    }
}

extension RGBColor {
    static let off = RGBColor(red: 0, green: 0, blue: 0)
}
