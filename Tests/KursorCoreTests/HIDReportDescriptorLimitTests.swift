import XCTest
@testable import KursorCore

/// A broken or hostile USB device must not be able to hang or crash Kursor with its descriptor.
final class HIDReportDescriptorLimitTests: XCTestCase {
    func testRejectsAHugeReportCount() {
        // Usage Page (vendor), Usage 1, Report Size 8, Report Count 0xFFFFFFFF, Feature.
        let bytes: [UInt8] = [0x06, 0x00, 0xFF, 0x09, 0x01, 0x75, 0x08, 0x97, 0xFF, 0xFF, 0xFF, 0xFF, 0xB1, 0x02]
        XCTAssertThrowsError(try HIDReportDescriptor(bytes)) { XCTAssertEqual($0 as? HIDReportDescriptor.ParseError, .tooLarge) }
    }

    func testRejectsAHugeReportSize() {
        let bytes: [UInt8] = [0x06, 0x00, 0xFF, 0x09, 0x01, 0x77, 0xFF, 0xFF, 0xFF, 0x7F, 0x95, 0x01, 0xB1, 0x02]
        XCTAssertThrowsError(try HIDReportDescriptor(bytes)) { XCTAssertEqual($0 as? HIDReportDescriptor.ParseError, .tooLarge) }
    }

    func testRejectsAReportThatGrowsPastTheLimit() {
        // 4096 fields of 8 bits fit once, but a second main item on the same report does not.
        let item: [UInt8] = [0x09, 0x01, 0x75, 0x08, 0x96, 0x00, 0x10, 0xB1, 0x02]
        let bytes: [UInt8] = [0x06, 0x00, 0xFF] + item + item
        XCTAssertThrowsError(try HIDReportDescriptor(bytes)) { XCTAssertEqual($0 as? HIDReportDescriptor.ParseError, .tooLarge) }
    }

    func testAcceptsAnOrdinaryReport() throws {
        let bytes: [UInt8] = [0x06, 0x00, 0xFF, 0x09, 0x01, 0x75, 0x08, 0x95, 0x40, 0xB1, 0x02]
        let descriptor = try HIDReportDescriptor(bytes)
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 0), 64)
    }
}

/// Limits on the descriptor as a whole, not just one report.
final class HIDReportDescriptorTotalLimitTests: XCTestCase {
    func testRejectsEndlessZeroBitFields() {
        // Zero-bit fields take no room in a report, so only the total field limit stops them.
        // Each item is Usage 1, Report Size 0, Report Count 4096, Feature: 5 × 4096 > 16384.
        let item: [UInt8] = [0x09, 0x01, 0x75, 0x00, 0x96, 0x00, 0x10, 0xB1, 0x02]
        let bytes: [UInt8] = [0x06, 0x00, 0xFF] + Array([[UInt8]](repeating: item, count: 5).joined())
        XCTAssertThrowsError(try HIDReportDescriptor(bytes)) { XCTAssertEqual($0 as? HIDReportDescriptor.ParseError, .tooLarge) }
    }

    func testDropsUsagesNoReportCanRead() throws {
        // Two usage ranges of 4095 each queue 8190 usages; only the first 4096 can ever be read.
        let range: [UInt8] = [0x19, 0x01, 0x2A, 0xFF, 0x0F]
        let bytes: [UInt8] = [0x06, 0x00, 0xFF] + range + range + [0x75, 0x01, 0x95, 0x08, 0x81, 0x02]
        let descriptor = try HIDReportDescriptor(bytes)
        XCTAssertEqual(descriptor.fields.map(\.usage), [1, 2, 3, 4, 5, 6, 7, 8])
        XCTAssertEqual(descriptor.fields.map(\.bitOffset), [0, 1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(descriptor.reportLength(.input, reportID: 0), 1)
    }

    func testKeepsOffsetsAcrossItems() throws {
        // Report 2: an 8-bit field, then two 16-bit fields that follow it.
        let bytes: [UInt8] = [0x06, 0x00, 0xFF, 0x85, 0x02,
                              0x09, 0x01, 0x75, 0x08, 0x95, 0x01, 0xB1, 0x02,
                              0x09, 0x02, 0x09, 0x03, 0x75, 0x10, 0x95, 0x02, 0xB1, 0x02]
        let descriptor = try HIDReportDescriptor(bytes)
        XCTAssertEqual(descriptor.fields.map(\.usage), [1, 2, 3])
        XCTAssertEqual(descriptor.fields.map(\.bitOffset), [0, 8, 24])
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 2), 6)
    }
}
