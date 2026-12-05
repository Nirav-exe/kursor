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

    /// The vendor-specific usage page where Logitech exposes HID++.
    public static let hidppUsagePage = 0xFF00
}

/// Finds and opens the G502's HID++ interface.
public enum DeviceFinder {
    public static func g502() -> HIDDevice? {
        HIDEnumerator.devices(vendorID: KnownDevices.logitechVendorID)
            .filter { KnownDevices.g502ProductIDs[$0.productID] != nil || $0.product.contains("G502") }
            .filter { $0.primaryUsagePage == KnownDevices.hidppUsagePage
                || $0.usagePairs.contains { $0.page == KnownDevices.hidppUsagePage } }
            // The long-report (20 byte) interface is the one that carries HID++ 2.0.
            .max { $0.maxOutputReportSize < $1.maxOutputReportSize }
    }
}
