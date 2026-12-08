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
