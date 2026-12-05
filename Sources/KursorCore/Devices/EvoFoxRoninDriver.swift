import Foundation

/// EvoFox Ronin TKL (wired).
///
/// The vendor's software is Windows-only and its protocol is not documented.
/// This driver stays a stub until the protocol is decoded (see docs/keyboard-protocol.md).
public final class EvoFoxRoninDriver: DeviceDriver, @unchecked Sendable {
    public let kind: DeviceKind = .keyboard
    public let displayName = "EvoFox Ronin TKL"
    let device: HIDDevice

    public init(device: HIDDevice) {
        self.device = device
    }

    public static func connect() -> EvoFoxRoninDriver? {
        guard let ids = KnownDevices.evofoxRonin else { return nil }
        // Pick the vendor-specific interface (usage page 0xFF00 or above), never the typing interface.
        guard let device = HIDEnumerator.devices(vendorID: ids.vendorID, productID: ids.productID)
            .first(where: { $0.primaryUsagePage >= 0xFF00 }) else { return nil }
        return EvoFoxRoninDriver(device: device)
    }

    public func setStaticColor(_ color: RGBColor) throws {
        throw DriverError.notImplemented("Keyboard colour")
    }

    public func apply(_ profile: Profile) throws {
        throw DriverError.notImplemented("Keyboard lighting")
    }
}
