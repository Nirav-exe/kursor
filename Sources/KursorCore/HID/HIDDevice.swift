import Foundation
import IOKit
import IOKit.hid

public enum HIDError: Error, CustomStringConvertible {
    case openFailed(IOReturn)
    case sendFailed(IOReturn)
    case emptyReport
    case notFound(String)

    public var description: String {
        switch self {
        case .openFailed(let r): return "Could not open the device (IOReturn 0x\(String(UInt32(bitPattern: r), radix: 16)))."
        case .sendFailed(let r): return "Could not send a report (IOReturn 0x\(String(UInt32(bitPattern: r), radix: 16)))."
        case .emptyReport: return "Tried to send an empty report."
        case .notFound(let what): return "Device not found: \(what). Is it plugged in?"
        }
    }
}

/// A thin, safe wrapper around one IOHIDDevice (one USB HID interface).
///
/// Input reports arrive on a private serial queue and are delivered to `onInputReport`.
/// Report bytes always start with the report ID when the device uses numbered reports.
public final class HIDDevice: @unchecked Sendable {
    public let ref: IOHIDDevice
    public var onInputReport: (([UInt8]) -> Void)?
    /// If set (before `open`), reports whose first byte is not in this list are dropped before
    /// they are copied, so typing and clicking on a shared interface cost nothing.
    public var acceptedReportIDs: [UInt8]?

    private let queue = DispatchQueue(label: "kursor.hid.device")
    private let bufferSize: Int
    private let buffer: UnsafeMutablePointer<UInt8>
    private var isOpen = false

    public init(_ ref: IOHIDDevice) {
        self.ref = ref
        let size = max(64, (IOHIDDeviceGetProperty(ref, kIOHIDMaxInputReportSizeKey as CFString) as? Int) ?? 64)
        self.bufferSize = size
        self.buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: size)
        self.buffer.initialize(repeating: 0, count: size)
    }

    deinit {
        close()
        buffer.deallocate()
    }

    // MARK: Properties

    private func property<T>(_ key: String) -> T? {
        IOHIDDeviceGetProperty(ref, key as CFString) as? T
    }

    public var vendorID: Int { property(kIOHIDVendorIDKey) ?? 0 }
    public var productID: Int { property(kIOHIDProductIDKey) ?? 0 }
    public var product: String { property(kIOHIDProductKey) ?? "Unknown" }
    public var manufacturer: String { property(kIOHIDManufacturerKey) ?? "Unknown" }
    public var transport: String { property(kIOHIDTransportKey) ?? "?" }
    public var primaryUsagePage: Int { property(kIOHIDPrimaryUsagePageKey) ?? 0 }
    public var primaryUsage: Int { property(kIOHIDPrimaryUsageKey) ?? 0 }
    public var maxInputReportSize: Int { property(kIOHIDMaxInputReportSizeKey) ?? 0 }
    public var maxOutputReportSize: Int { property(kIOHIDMaxOutputReportSizeKey) ?? 0 }
    public var maxFeatureReportSize: Int { property(kIOHIDMaxFeatureReportSizeKey) ?? 0 }
    public var locationID: Int { property(kIOHIDLocationIDKey) ?? 0 }
    public var reportDescriptor: [UInt8] {
        guard let data: Data = property(kIOHIDReportDescriptorKey) else { return [] }
        return [UInt8](data)
    }

    /// All (usagePage, usage) pairs of the interface's top-level collections.
    public var usagePairs: [(page: Int, usage: Int)] {
        guard let pairs: [[String: Any]] = property(kIOHIDDeviceUsagePairsKey) else { return [] }
        return pairs.map {
            (($0[kIOHIDDeviceUsagePageKey] as? Int) ?? 0, ($0[kIOHIDDeviceUsageKey] as? Int) ?? 0)
        }
    }

    // MARK: Open / close

    public func open() throws {
        guard !isOpen else { return }
        let result = IOHIDDeviceOpen(ref, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else { throw HIDError.openFailed(result) }

        IOHIDDeviceSetDispatchQueue(ref, queue)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(ref, buffer, bufferSize, { context, _, _, _, _, report, length in
            guard let context else { return }
            let device = Unmanaged<HIDDevice>.fromOpaque(context).takeUnretainedValue()
            if let accepted = device.acceptedReportIDs {
                guard length > 0, accepted.contains(report[0]) else { return }
            }
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            device.onInputReport?(bytes)
        }, context)
        IOHIDDeviceSetCancelHandler(ref) { [ref] in
            IOHIDDeviceClose(ref, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        IOHIDDeviceActivate(ref)
        isOpen = true
    }

    public func close() {
        guard isOpen else { return }
        isOpen = false
        IOHIDDeviceCancel(ref)
    }

    // MARK: Reports

    /// Sends an output report. `bytes[0]` must be the report ID (0 if the device has none).
    public func sendOutputReport(_ bytes: [UInt8]) throws {
        try setReport(kIOHIDReportTypeOutput, bytes)
    }

    /// Sends a feature report. `bytes[0]` must be the report ID (0 if the device has none).
    public func sendFeatureReport(_ bytes: [UInt8]) throws {
        try setReport(kIOHIDReportTypeFeature, bytes)
    }

    private func setReport(_ type: IOHIDReportType, _ bytes: [UInt8]) throws {
        guard let reportID = bytes.first else { throw HIDError.emptyReport }
        let result = bytes.withUnsafeBufferPointer { ptr in
            IOHIDDeviceSetReport(ref, type, CFIndex(reportID), ptr.baseAddress!, ptr.count)
        }
        guard result == kIOReturnSuccess else { throw HIDError.sendFailed(result) }
    }
}

extension HIDDevice: CustomStringConvertible {
    public var description: String {
        String(format: "%@ %@ [%04X:%04X] page 0x%04X usage 0x%04X", manufacturer, product, vendorID, productID, primaryUsagePage, primaryUsage)
    }
}
