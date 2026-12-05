import Foundation

/// Remembers which devices were connected, so the app can tell when one has just appeared
/// (and push the active profile to it once).
public struct ConnectionTracker: Sendable {
    public private(set) var connected: Set<DeviceKind> = []

    public init() {}

    /// Records the devices connected now and returns the ones that were not connected before.
    public mutating func update(_ now: Set<DeviceKind>) -> Set<DeviceKind> {
        let appeared = now.subtracting(connected)
        connected = now
        return appeared
    }
}

extension HIDError {
    /// IOReturn 0xE00002E2 (kIOReturnNotPermitted), seen when opening the G502 right after
    /// it is plugged in. Opening again about a second later works.
    public var isTransientOpenFailure: Bool {
        if case .openFailed(let result) = self { return UInt32(bitPattern: result) == 0xE000_02E2 }
        return false
    }
}
