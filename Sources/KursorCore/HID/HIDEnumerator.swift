import Foundation
import IOKit.hid

/// Lists HID interfaces without opening them.
///
/// Listing does not need any macOS permission. Opening a keyboard or mouse *input*
/// interface would need Input Monitoring, so Kursor only opens vendor-specific
/// interfaces (the ones used for lighting and settings).
public enum HIDEnumerator {
    /// All HID interfaces matching the given properties (nil = every HID interface).
    public static func devices(matching criteria: [String: Int]? = nil) -> [HIDDevice] {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(manager, criteria as CFDictionary?)
        guard let set = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else { return [] }
        return set.map(HIDDevice.init).sorted {
            ($0.vendorID, $0.productID, $0.primaryUsagePage, $0.primaryUsage)
                < ($1.vendorID, $1.productID, $1.primaryUsagePage, $1.primaryUsage)
        }
    }

    public static func devices(vendorID: Int, productID: Int? = nil) -> [HIDDevice] {
        var criteria = [kIOHIDVendorIDKey: vendorID]
        if let productID { criteria[kIOHIDProductIDKey] = productID }
        return devices(matching: criteria)
    }
}
