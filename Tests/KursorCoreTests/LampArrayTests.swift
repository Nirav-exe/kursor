import XCTest
@testable import KursorCore

/// A LampArray report descriptor laid out like the example in Microsoft's Dynamic Lighting
/// documentation: six feature reports, IDs 1 to 6, each in its own logical collection.
let sampleLampArrayDescriptor: [UInt8] = [
    0x05, 0x59,                    // Usage Page (Lighting and Illumination)
    0x09, 0x01,                    // Usage (LampArray)
    0xA1, 0x01,                    // Collection (Application)
    // Report 1: LampArrayAttributesReport
    0x85, 0x01, 0x09, 0x02, 0xA1, 0x02,
    0x09, 0x03,                                            // LampCount
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00, 0x75, 0x10, 0x95, 0x01, 0xB1, 0x03,
    0x09, 0x04, 0x09, 0x05, 0x09, 0x06, 0x09, 0x07, 0x09, 0x08, // box W/H/D, kind, min interval
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0xFF, 0x7F, 0x75, 0x20, 0x95, 0x05, 0xB1, 0x03,
    0xC0,
    // Report 2: LampAttributesRequestReport
    0x85, 0x02, 0x09, 0x20, 0xA1, 0x02,
    0x09, 0x21,                                            // LampId
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00, 0x75, 0x10, 0x95, 0x01, 0xB1, 0x02,
    0xC0,
    // Report 3: LampAttributesResponseReport
    0x85, 0x03, 0x09, 0x22, 0xA1, 0x02,
    0x09, 0x21,
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00, 0x75, 0x10, 0x95, 0x01, 0xB1, 0x02,
    0x09, 0x23, 0x09, 0x24, 0x09, 0x25, 0x09, 0x27, 0x09, 0x26, // X, Y, Z, latency, purposes
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0xFF, 0x7F, 0x75, 0x20, 0x95, 0x05, 0xB1, 0x02,
    0x09, 0x28, 0x09, 0x29, 0x09, 0x2A, 0x09, 0x2B,             // R, G, B, intensity levels
    0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x04, 0xB1, 0x02,
    0x09, 0x2C, 0x09, 0x2D,                                     // programmable, input binding
    0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x02, 0xB1, 0x02,
    0xC0,
    // Report 4: LampMultiUpdateReport, 8 lamps
    0x85, 0x04, 0x09, 0x50, 0xA1, 0x02,
    0x09, 0x03, 0x09, 0x55,                                     // LampCount, flags
    0x15, 0x00, 0x25, 0x08, 0x75, 0x08, 0x95, 0x02, 0xB1, 0x02,
    0x09, 0x21,                                                 // LampId × 8
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00, 0x75, 0x10, 0x95, 0x08, 0xB1, 0x02,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,             // R G B I × 8
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x20, 0xB1, 0x02,
    0xC0,
    // Report 5: LampRangeUpdateReport
    0x85, 0x05, 0x09, 0x60, 0xA1, 0x02,
    0x09, 0x55,
    0x15, 0x00, 0x25, 0x08, 0x75, 0x08, 0x95, 0x01, 0xB1, 0x02,
    0x09, 0x61, 0x09, 0x62,                                     // first, last
    0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00, 0x75, 0x10, 0x95, 0x02, 0xB1, 0x02,
    0x09, 0x51, 0x09, 0x52, 0x09, 0x53, 0x09, 0x54,
    0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x04, 0xB1, 0x02,
    0xC0,
    // Report 6: LampArrayControlReport
    0x85, 0x06, 0x09, 0x70, 0xA1, 0x02,
    0x09, 0x71,                                                 // AutonomousMode
    0x15, 0x00, 0x25, 0x01, 0x75, 0x08, 0x95, 0x01, 0xB1, 0x02,
    0xC0,
    0xC0,
]

final class LampArrayTests: XCTestCase {
    private func codec() throws -> LampArrayProtocol {
        try LampArrayProtocol(descriptor: HIDReportDescriptor(sampleLampArrayDescriptor))
    }

    func testDescriptorReportSizes() throws {
        let descriptor = try HIDReportDescriptor(sampleLampArrayDescriptor)
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 1), 23)   // 2 + 5×4 bytes + ID
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 2), 3)
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 3), 29)
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 4), 51)   // 2 + 8×2 + 32 + ID
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 5), 10)
        XCTAssertEqual(descriptor.reportLength(.feature, reportID: 6), 2)
        XCTAssertEqual(descriptor.fields(page: 0x59, usage: 0x51).count, 9) // 8 multi + 1 range
        XCTAssertEqual(descriptor.fields(page: 0x59, usage: 0x03).first?.collectionUsage, 0x02)
    }

    func testTruncatedDescriptorIsRejected() {
        XCTAssertThrowsError(try HIDReportDescriptor([0x05, 0x59, 0x27, 0xFF]))
        XCTAssertThrowsError(try HIDReportDescriptor([0xC0]))
    }

    func testFindsEachReport() throws {
        let codec = try codec()
        XCTAssertEqual(codec.attributesReportID, 1)
        XCTAssertEqual(codec.lampRequestReportID, 2)
        XCTAssertEqual(codec.lampResponseReportID, 3)
        XCTAssertEqual(codec.multiUpdateReportID, 4)
        XCTAssertEqual(codec.rangeUpdateReportID, 5)
        XCTAssertEqual(codec.controlReportID, 6)
        XCTAssertEqual(codec.multiUpdateCapacity, 8)
    }

    func testParsesAttributes() throws {
        var report = [UInt8](repeating: 0, count: 23)
        report[0] = 1
        report[1] = 87                                         // 87 lamps
        report[3...6] = [0x80, 0x1A, 0x06, 0x00]               // 400,000 µm wide
        report[19...22] = [0x10, 0x27, 0x00, 0x00]             // 10,000 µs
        report[15] = 1                                         // keyboard
        let attributes = try codec().parseAttributes(report)
        XCTAssertEqual(attributes.lampCount, 87)
        XCTAssertEqual(attributes.width, 400_000)
        XCTAssertEqual(attributes.kind, .keyboard)
        XCTAssertEqual(attributes.minUpdateInterval, 10_000)
    }

    func testLampRequestAndResponse() throws {
        let codec = try codec()
        XCTAssertEqual(codec.lampRequest(lampID: 300), [2, 0x2C, 0x01])

        var response = [UInt8](repeating: 0, count: 29)
        response[0] = 3
        response[1] = 5                                        // lamp 5
        response[3...6] = [0xE8, 0x03, 0x00, 0x00]             // x = 1000
        response[19...20] = [1, 0]                             // purposes: control
        response[23...26] = [255, 255, 255, 1]                 // colour levels
        response[27] = 1                                       // programmable
        let lamp = codec.parseLamp(response)
        XCTAssertEqual(lamp.id, 5)
        XCTAssertEqual(lamp.x, 1000)
        XCTAssertEqual(lamp.purposes, 1)
        XCTAssertEqual(lamp.levels, .standard)
        XCTAssertTrue(lamp.isProgrammable)
    }

    func testControlAndRangeUpdate() throws {
        let codec = try codec()
        XCTAssertEqual(codec.control(autonomous: false), [6, 0])
        XCTAssertEqual(codec.control(autonomous: true), [6, 1])
        let report = codec.rangeUpdate(first: 0, last: 86, color: RGBColor(red: 255, green: 128, blue: 0))
        XCTAssertEqual(report, [5, 1, 0, 0, 86, 0, 255, 128, 0, 1])
    }

    func testMultiUpdateSplitsAndMarksTheLastReport() throws {
        let codec = try codec()
        let colors = (0..<10).map { (lampID: $0, color: RGBColor(red: UInt8($0), green: 0, blue: 255)) }
        let reports = codec.multiUpdate(colors)
        XCTAssertEqual(reports.count, 2)
        XCTAssertEqual(Array(reports[0].prefix(3)), [4, 8, 0])        // 8 lamps, not complete yet
        XCTAssertEqual(Array(reports[1].prefix(3)), [4, 2, 1])        // 2 lamps, complete
        XCTAssertEqual(Array(reports[1][3...6]), [8, 0, 9, 0])        // lamp IDs 8 and 9
        XCTAssertEqual(Array(reports[1][19...26]), [8, 0, 255, 1, 9, 0, 255, 1])
    }

    func testBrightnessAndLevels() {
        let half = LampArrayProtocol.channels(RGBColor(red: 255, green: 0, blue: 100), brightness: 0.5, levels: .standard)
        XCTAssertEqual(half.red, 128)
        XCTAssertEqual(half.blue, 50)
        XCTAssertEqual(half.intensity, 1)
        let onOff = LampArrayProtocol.Levels(red: 1, green: 1, blue: 1, intensity: 1)
        let dim = LampArrayProtocol.channels(RGBColor(red: 255, green: 40, blue: 0), brightness: 1, levels: onOff)
        XCTAssertEqual([dim.red, dim.green, dim.blue], [1, 0, 0])
        XCTAssertEqual(LampArrayProtocol.channels(.off, brightness: 1, levels: .standard).intensity, 0)
    }

    func testColumnsFollowPosition() {
        let lamps = [0, 50, 100, 200].enumerated().map { index, x in
            LampArrayProtocol.Lamp(id: index, x: x, y: 0, z: 0, purposes: 1, levels: .standard, isProgrammable: true)
        }
        XCTAssertEqual(LampArrayProtocol.columns(for: lamps, count: 4), [0: 0, 1: 1, 2: 2, 3: 3])
    }

    func testGridUsesBothAxes() {
        let positions = [(0, 0), (100, 0), (0, 60), (100, 60)]
        let lamps = positions.enumerated().map { index, p in
            LampArrayProtocol.Lamp(id: index, x: p.0, y: p.1, z: 0, purposes: 1, levels: .standard, isProgrammable: true)
        }
        let grid = LampArrayProtocol.grid(for: lamps, columns: 2, rows: 6)
        XCTAssertEqual(grid[0]?.column, 0); XCTAssertEqual(grid[0]?.row, 0)
        XCTAssertEqual(grid[3]?.column, 1); XCTAssertEqual(grid[3]?.row, 5)
    }
}
