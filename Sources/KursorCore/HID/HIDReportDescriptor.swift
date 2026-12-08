import Foundation

/// A small parser for USB HID report descriptors.
///
/// A device's report descriptor says how each of its reports is laid out: which values it
/// holds, how many bits each takes and where it sits. Kursor uses this for devices whose
/// report IDs and field sizes are not fixed, such as Dynamic Lighting (LampArray) devices.
/// The rules follow the USB "Device Class Definition for HID 1.11", section 6.2.2.
public struct HIDReportDescriptor: Sendable {
    public enum ReportType: Sendable, Hashable { case input, output, feature }

    /// One value inside a report.
    public struct Field: Sendable, Hashable {
        public var type: ReportType
        public var reportID: UInt8
        public var usagePage: UInt16
        public var usage: UInt16
        /// Usage of the innermost collection on the same usage page, if any.
        public var collectionUsage: UInt16?
        /// Bit position after the report ID byte.
        public var bitOffset: Int
        public var bitSize: Int
    }

    public private(set) var fields: [Field] = []
    /// Size of each report in bits, after the report ID byte.
    public private(set) var reportBits: [ReportKey: Int] = [:]

    public struct ReportKey: Sendable, Hashable {
        public var type: ReportType
        public var reportID: UInt8
    }

    public enum ParseError: Error, Equatable { case truncated, unbalancedCollection, tooLarge }

    /// Limits that no real keyboard, mouse or lamp array comes near. A broken or hostile device
    /// could otherwise declare billions of fields, so Kursor would hang or overflow parsing it.
    static let maxReportSize = 256          // bits in one field
    static let maxReportCount = 4096        // fields in one main item
    static let maxReportBits = 8 * 4096     // bits in one report (4 KB)
    static let maxFields = 16_384           // fields in the whole descriptor

    public init(_ bytes: [UInt8]) throws {
        struct Globals {
            var usagePage: UInt32 = 0
            var reportSize = 0
            var reportCount = 0
            var reportID: UInt8 = 0
        }
        var globals = Globals()
        var stack: [Globals] = []
        var usages: [UInt32] = []          // extended usages: page << 16 | id
        var usageMin: UInt32?
        var collections: [UInt32] = []

        func extended(_ value: UInt32, size: Int) -> UInt32 {
            size == 4 ? value : (globals.usagePage << 16) | (value & 0xFFFF)
        }

        var i = 0
        while i < bytes.count {
            let prefix = bytes[i]
            if prefix == 0xFE {                       // long item: skip it
                guard i + 2 < bytes.count else { throw ParseError.truncated }
                i += 3 + Int(bytes[i + 1])
                continue
            }
            let size = [0, 1, 2, 4][Int(prefix & 0x03)]
            let type = (prefix >> 2) & 0x03
            let tag = prefix >> 4
            guard i + 1 + size <= bytes.count else { throw ParseError.truncated }
            var value: UInt32 = 0
            for b in 0..<size { value |= UInt32(bytes[i + 1 + b]) << (8 * b) }
            i += 1 + size

            switch (type, tag) {
            // Main items
            case (0, 0x8), (0, 0x9), (0, 0xB):
                let reportType: ReportType = tag == 0x8 ? .input : tag == 0x9 ? .output : .feature
                let key = ReportKey(type: reportType, reportID: globals.reportID)
                let offset = reportBits[key] ?? 0
                let fieldSize = globals.reportSize, fieldCount = globals.reportCount
                guard fieldSize * fieldCount <= Self.maxReportBits - offset else {
                    throw ParseError.tooLarge
                }
                // A field without usages is padding. Constant fields that do have usages are
                // read-only values (LampArray marks its attributes this way), so they count.
                if !usages.isEmpty {
                    // Zero-bit fields take no room in a report, so only this total stops a
                    // descriptor from listing them without end.
                    guard fields.count + fieldCount <= Self.maxFields else { throw ParseError.tooLarge }
                    let isVariable = value & 0x02 != 0
                    let collection = collections.last { $0 >> 16 == globals.usagePage }
                    for index in 0..<fieldCount {
                        let usage = isVariable ? usages[min(index, usages.count - 1)] : usages[0]
                        fields.append(Field(
                            type: reportType, reportID: globals.reportID,
                            usagePage: UInt16(usage >> 16), usage: UInt16(usage & 0xFFFF),
                            collectionUsage: collection.map { UInt16($0 & 0xFFFF) },
                            bitOffset: offset + index * fieldSize, bitSize: fieldSize))
                    }
                }
                reportBits[key] = offset + fieldSize * fieldCount
                usages = []; usageMin = nil
            case (0, 0xA):                            // Collection
                collections.append(usages.first ?? 0)
                usages = []; usageMin = nil
            case (0, 0xC):                            // End Collection
                guard collections.popLast() != nil else { throw ParseError.unbalancedCollection }
                usages = []; usageMin = nil
            // Global items
            case (1, 0x0): globals.usagePage = value & 0xFFFF
            case (1, 0x7):
                guard value <= Self.maxReportSize else { throw ParseError.tooLarge }
                globals.reportSize = Int(value)
            case (1, 0x8): globals.reportID = UInt8(truncatingIfNeeded: value)
            case (1, 0x9):
                guard value <= Self.maxReportCount else { throw ParseError.tooLarge }
                globals.reportCount = Int(value)
            case (1, 0xA): stack.append(globals)
            case (1, 0xB): if let top = stack.popLast() { globals = top }
            // Local items
            // A main item reads at most maxReportCount usages, so any past that are never used.
            // Dropping them keeps a descriptor from piling up usages without end.
            case (2, 0x0):
                if usages.count < Self.maxReportCount { usages.append(extended(value, size: size)) }
            case (2, 0x1): usageMin = extended(value, size: size)
            case (2, 0x2):
                if let low = usageMin {
                    let high = extended(value, size: size)
                    if high >= low, high - low < 4096 {
                        usages.append(contentsOf: (low...high).prefix(max(0, Self.maxReportCount - usages.count)))
                    }
                    usageMin = nil
                }
            default: break                            // logical/physical ranges, units, strings
            }
        }
    }

    /// Fields with this usage, in report order.
    public func fields(page: UInt16, usage: UInt16, type: ReportType? = nil) -> [Field] {
        fields.filter { $0.usagePage == page && $0.usage == usage && (type == nil || $0.type == type) }
    }

    /// Length in bytes of a report, including its report ID byte when it has one.
    public func reportLength(_ type: ReportType, reportID: UInt8) -> Int {
        let bits = reportBits[ReportKey(type: type, reportID: reportID)] ?? 0
        return (bits + 7) / 8 + (reportID == 0 ? 0 : 1)
    }
}

/// Reads and writes values at a field's bit position. Byte 0 is the report ID when present.
public enum HIDReportBits {
    public static func read(_ report: [UInt8], _ field: HIDReportDescriptor.Field) -> UInt32 {
        let base = field.reportID == 0 ? 0 : 8
        var value: UInt32 = 0
        for bit in 0..<min(field.bitSize, 32) {
            let position = base + field.bitOffset + bit
            guard position / 8 < report.count else { break }
            if report[position / 8] >> (position % 8) & 1 == 1 { value |= 1 << bit }
        }
        return value
    }

    public static func write(_ value: UInt32, into report: inout [UInt8], _ field: HIDReportDescriptor.Field) {
        let base = field.reportID == 0 ? 0 : 8
        for bit in 0..<min(field.bitSize, 32) {
            let position = base + field.bitOffset + bit
            guard position / 8 < report.count else { break }
            if value >> bit & 1 == 1 {
                report[position / 8] |= 1 << (position % 8)
            } else {
                report[position / 8] &= ~(1 << (position % 8))
            }
        }
    }
}
