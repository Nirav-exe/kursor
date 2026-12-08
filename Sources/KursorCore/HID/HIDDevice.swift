import Foundation
import IOKit
import IOKit.hid

public enum HIDError: Error, CustomStringConvertible {
    case openFailed(IOReturn)
    case sendFailed(IOReturn)
    case receiveFailed(IOReturn)
    case emptyReport
    case notFound(String)

    public var description: String {
        switch self {
        case .openFailed(let r): return "Could not open the device (IOReturn 0x\(String(UInt32(bitPattern: r), radix: 16)))."
        case .sendFailed(let r): return "Could not send a report (IOReturn 0x\(String(UInt32(bitPattern: r), radix: 16)))."
        case .receiveFailed(let r): return "Could not read a report (IOReturn 0x\(String(UInt32(bitPattern: r), radix: 16)))."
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
    private var isOpen = false

    /// The largest input report buffer Kursor keeps. Every reply it reads is 64 bytes or less, and
    /// the size comes from the device itself, so a broken or hostile one can't ask for gigabytes.
    static let maxInputBufferSize = 4096

    public init(_ ref: IOHIDDevice) {
        self.ref = ref
        let declared = (IOHIDDeviceGetProperty(ref, kIOHIDMaxInputReportSizeKey as CFString) as? Int) ?? 64
        self.bufferSize = min(max(64, declared), Self.maxInputBufferSize)
    }

    deinit {
        close()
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
        // The callback's context holds one retain on `state`, given back only in the cancel
        // handler. IOKit can still deliver a report after IOHIDDeviceCancel returns, so the
        // buffer must outlive this object and stay valid until macOS says it is done.
        let state = InputState(size: bufferSize, device: self)
        let context = Unmanaged.passRetained(state).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(ref, state.buffer, state.size, { context, _, _, _, _, report, length in
            guard let context else { return }
            let state = Unmanaged<InputState>.fromOpaque(context).takeUnretainedValue()
            guard let device = state.device else { return }   // closed and gone
            if let accepted = device.acceptedReportIDs {
                guard length > 0, accepted.contains(report[0]) else { return }
            }
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            device.onInputReport?(bytes)
        }, context)
        IOHIDDeviceSetCancelHandler(ref) { [ref, state] in
            IOHIDDeviceClose(ref, IOOptionBits(kIOHIDOptionsTypeNone))
            Unmanaged.passUnretained(state).release()   // balances passRetained in open()
        }
        IOHIDDeviceActivate(ref)
        isOpen = true
    }

    /// Stops input reports and closes the device. macOS finishes asynchronously; the report
    /// buffer is freed only after its cancel handler has run.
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

    /// Reads a feature report. The result starts with the report ID when `reportID` isn't 0.
    public func getFeatureReport(reportID: UInt8, length: Int) throws -> [UInt8] {
        var buffer = [UInt8](repeating: 0, count: max(length, 1))
        buffer[0] = reportID
        var size = CFIndex(buffer.count)
        let result = buffer.withUnsafeMutableBufferPointer { ptr in
            IOHIDDeviceGetReport(ref, kIOHIDReportTypeFeature, CFIndex(reportID), ptr.baseAddress!, &size)
        }
        guard result == kIOReturnSuccess else { throw HIDError.receiveFailed(result) }
        return Array(buffer.prefix(max(0, min(size, buffer.count))))
    }

    private func setReport(_ type: IOHIDReportType, _ bytes: [UInt8]) throws {
        guard let reportID = bytes.first else { throw HIDError.emptyReport }
        let result = bytes.withUnsafeBufferPointer { ptr in
            IOHIDDeviceSetReport(ref, type, CFIndex(reportID), ptr.baseAddress!, ptr.count)
        }
        guard result == kIOReturnSuccess else { throw HIDError.sendFailed(result) }
    }
}

/// Everything the input-report callback touches while a device is open. It holds the device
/// weakly, so a report that arrives while the device is being released is simply dropped.
private final class InputState: @unchecked Sendable {
    let buffer: UnsafeMutablePointer<UInt8>
    let size: Int
    weak var device: HIDDevice?

    init(size: Int, device: HIDDevice) {
        self.size = size
        self.buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: size)
        self.buffer.initialize(repeating: 0, count: size)
        self.device = device
    }

    deinit { buffer.deallocate() }
}

extension HIDDevice: CustomStringConvertible {
    public var description: String {
        String(format: "%@ %@ [%04X:%04X] page 0x%04X usage 0x%04X", manufacturer, product, vendorID, productID, primaryUsagePage, primaryUsage)
    }
}
