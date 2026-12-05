import XCTest
@testable import KursorCore

final class DPITests: XCTestCase {
    func testParsesRangeWithStep() {
        // sensor 0: 100, step 50, 25600, end
        let payload: [UInt8] = [0x00, 0x00, 0x64, 0xE0, 0x32, 0x64, 0x00, 0x00, 0x00]
        XCTAssertEqual(DPICapability.parse(sensorDPIList: payload), .range(min: 100, max: 25600, step: 50))
    }

    func testParsesFixedList() {
        let payload: [UInt8] = [0x00, 0x01, 0x90, 0x03, 0x20, 0x06, 0x40, 0x00, 0x00]
        XCTAssertEqual(DPICapability.parse(sensorDPIList: payload), .list([400, 800, 1600]))
    }

    func testEmptyListIsNil() {
        XCTAssertNil(DPICapability.parse(sensorDPIList: [0x00, 0x00, 0x00]))
    }

    func testClampSnapsToStep() {
        let range = DPICapability.range(min: 100, max: 25600, step: 50)
        XCTAssertEqual(range.clamp(1620), 1600)
        XCTAssertEqual(range.clamp(1630), 1650)
        XCTAssertEqual(range.clamp(10), 100)
        XCTAssertEqual(range.clamp(99_999), 25600)
    }

    func testClampPicksNearestListValue() {
        XCTAssertEqual(DPICapability.list([400, 800, 1600]).clamp(1000), 800)
    }
}
