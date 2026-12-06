import Foundation

public enum DeviceKind: String, Codable, Sendable, Hashable { case keyboard, mouse }

public enum DriverError: Error, CustomStringConvertible {
    case notImplemented(String)

    public var description: String {
        switch self {
        case .notImplemented(let what): return "\(what) is not supported yet."
        }
    }
}

/// One physical device Kursor can control. Each device model gets one driver.
public protocol DeviceDriver: AnyObject, Sendable {
    var kind: DeviceKind { get }
    var displayName: String { get }
    /// Pushes the part of a profile that belongs to this device.
    func apply(_ profile: Profile) throws
}

/// USB IDs for the devices Kursor knows about.
public enum KnownDevices {
    public static let logitechVendorID = 0x046D

    /// Wired G502 family product IDs (from libratbag / Solaar device lists).
    /// The probe tool confirms which one is plugged in.
    public static let g502ProductIDs: [Int: String] = [
        0xC07D: "G502 Proteus Core",
        0xC332: "G502 Proteus Spectrum",
        0xC08B: "G502 HERO",
        0xC08D: "G502 LIGHTSPEED (cable)",
        0xC098: "G502 X",
        0xC099: "G502 X LIGHTSPEED (cable)",
        0xC09D: "G502 X PLUS (cable)",
    ]

    /// EvoFox Ronin wired (Evision controller). Reported in OpenRGB issue #5131 and
    /// github.com/sumitraj-saroj/evofox-ronin. The probe confirms the TKL uses the same IDs.
    public static let evofoxRonin = (vendorID: 0x320F, productID: 0x5055)

    /// Evision's USB vendor ID, used by many keyboard brands that build on its controller.
    public static let evisionVendorID = 0x320F

    /// Models tried on real hardware. Others that Kursor finds are shown as untested.
    public static func isConfirmed(vendorID: Int, productID: Int) -> Bool {
        (vendorID == logitechVendorID && productID == 0xC08B)                       // G502 HERO
            || (vendorID == evofoxRonin.vendorID && productID == evofoxRonin.productID) // EvoFox Ronin TKL
    }

    /// The vendor-specific usage page where Logitech exposes HID++ over USB.
    public static let hidppUsagePage = 0xFF00
    /// The one Logitech uses for HID++ over Bluetooth.
    public static let hidppBluetoothUsagePage = 0xFF43

    /// Logitech USB receivers that speak HID++, with how many devices each can pair
    /// (from Solaar's device list). The mouse sits behind the receiver at device index 1 or above.
    public static let logitechReceivers: [Int: (kind: String, slots: Int)] = [
        0xC52B: ("Unifying", 6), 0xC532: ("Unifying", 6), 0xC548: ("Bolt", 6),
        0xC539: ("LIGHTSPEED", 1), 0xC53A: ("LIGHTSPEED", 1), 0xC53D: ("LIGHTSPEED", 1),
        0xC53F: ("LIGHTSPEED", 1), 0xC541: ("LIGHTSPEED", 1), 0xC545: ("LIGHTSPEED", 1),
        0xC547: ("LIGHTSPEED", 1),
        0xC52F: ("Nano", 1), 0xC531: ("Nano", 1), 0xC534: ("Nano", 2), 0xC537: ("Nano", 2),
    ]

    /// How many paired-device slots to try on a receiver, or nil if it isn't one.
    public static func receiverSlots(productID: Int, product: String) -> Int? {
        if let known = logitechReceivers[productID] { return known.slots }
        return product.localizedCaseInsensitiveContains("receiver") ? 6 : nil
    }
}

/// Finds the settings interfaces of supported devices, without opening them.
public enum DeviceFinder {
    /// The G502's HID++ interface.
    public static func g502() -> HIDDevice? {
        logitechCandidates().first {
            KnownDevices.g502ProductIDs[$0.productID] != nil || $0.product.contains("G502")
        }
    }

    /// The first Logitech HID++ device that hasn't already turned out not to be a mouse.
    public static func logitechMouse() -> HIDDevice? {
        logitechCandidates().first { !rejected.contains(key(for: $0)) }
    }

    /// Every Logitech HID++ interface (cable, receiver or Bluetooth), one per device, G502 models first.
    /// Keyboards and headsets have HID++ too, so the driver checks for the DPI feature after opening.
    public static func logitechCandidates() -> [HIDDevice] {
        let pages = [KnownDevices.hidppUsagePage, KnownDevices.hidppBluetoothUsagePage]
        let hidpp = HIDEnumerator.devices(vendorID: KnownDevices.logitechVendorID)
            .filter { pages.contains($0.primaryUsagePage) || $0.usagePairs.contains { pages.contains($0.page) } }
            // The long-report (20 byte) interface is the one that carries HID++ 2.0.
            .filter { $0.maxOutputReportSize >= 20 || $0.maxInputReportSize >= 20 }
        return onePerDevice(hidpp).sorted { a, b in
            let aKnown = KnownDevices.g502ProductIDs[a.productID] != nil
            let bKnown = KnownDevices.g502ProductIDs[b.productID] != nil
            return aKnown != bKnown ? aKnown : a.productID < b.productID
        }
    }

    /// Every Evision-controller keyboard's lighting interface, one per device, EvoFox Ronin first.
    public static func evisionCandidates() -> [HIDDevice] {
        let vendor = HIDEnumerator.devices(vendorID: KnownDevices.evisionVendorID)
            .filter { $0.primaryUsagePage >= 0xFF00 || $0.usagePairs.contains { $0.page >= 0xFF00 } }
        return onePerDevice(vendor).sorted { a, b in
            let aKnown = a.productID == KnownDevices.evofoxRonin.productID
            let bKnown = b.productID == KnownDevices.evofoxRonin.productID
            return aKnown != bKnown ? aKnown : a.productID < b.productID
        }
    }

    /// The first Evision keyboard that hasn't already failed the handshake.
    public static func evisionKeyboard() -> HIDDevice? {
        evisionCandidates().first { !rejected.contains(key(for: $0)) }
    }

    // MARK: Devices that turned out not to fit

    /// Remembers an interface that answered but isn't something Kursor can drive (a Logitech
    /// keyboard, or an Evision board that doesn't speak this protocol), so plug-in checks don't
    /// keep reopening it. Forgotten when Kursor restarts.
    public static func reject(_ device: HIDDevice) {
        lock.lock(); rejectedKeys.insert(key(for: device)); lock.unlock()
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var rejectedKeys: Set<String> = []
    private static var rejected: Set<String> {
        lock.lock(); defer { lock.unlock() }
        return rejectedKeys
    }

    private static func key(for device: HIDDevice) -> String {
        "\(device.vendorID):\(device.productID):\(device.locationID)"
    }

    /// Keeps the interface with the largest output report for each physical device.
    private static func onePerDevice(_ devices: [HIDDevice]) -> [HIDDevice] {
        var best: [String: HIDDevice] = [:]
        for device in devices {
            let id = "\(device.vendorID):\(device.productID):\(device.locationID)"
            if let current = best[id], current.maxOutputReportSize >= device.maxOutputReportSize { continue }
            best[id] = device
        }
        return Array(best.values)
    }
}
