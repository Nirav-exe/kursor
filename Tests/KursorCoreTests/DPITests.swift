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

final class DPIPresetTests: XCTestCase {
    func testG502HeroPresetsCoverWholeRange() {
        let presets = DPICapability.g502Hero.presets
        XCTAssertEqual(presets.first, 100)
        XCTAssertEqual(presets.last, 25600)
        XCTAssertEqual(presets, presets.sorted())
        XCTAssertEqual(Set(presets).count, presets.count)
        XCTAssertTrue(presets.contains(1600))
        XCTAssertTrue(presets.contains(16000))
    }

    func testNoGapIsMoreThanDouble() {
        for capability in [DPICapability.g502Hero, .range(min: 200, max: 3200, step: 100),
                           .list([400, 800, 1600, 3200])] {
            let p = capability.presets
            for (a, b) in zip(p, p.dropFirst()) { XCTAssertLessThanOrEqual(b, a * 2, "\(a) -> \(b)") }
        }
    }

    func testPresetsAreValuesTheSensorAccepts() {
        let capability = DPICapability.range(min: 120, max: 4000, step: 40)
        for value in capability.presets {
            XCTAssertEqual(capability.clamp(value), value)
            XCTAssertTrue((120...4000).contains(value))
        }
    }

    func testListSensorKeepsItsOwnValues() {
        let capability = DPICapability.list([400, 800, 1600, 3200])
        XCTAssertTrue(capability.presets.allSatisfy { [400, 800, 1600, 3200].contains($0) })
    }

    func testNewLevelIsNextPresetAboveTheLast() {
        XCTAssertEqual(DPICapability.g502Hero.newLevel(after: [800, 1600, 4000]), 4800)
    }

    func testNewLevelAtTheTopPicksAnUnusedPreset() {
        XCTAssertEqual(DPICapability.g502Hero.newLevel(after: [800, 25600]), 20000)
    }

    func testNewLevelForEmptyListStartsAt800() {
        XCTAssertEqual(DPICapability.g502Hero.newLevel(after: []), 800)
    }
}
