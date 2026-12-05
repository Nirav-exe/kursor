import XCTest
@testable import KursorCore

final class EvisionProtocolTests: XCTestCase {
    func testBeginPacket() {
        let p = EvisionProtocol.begin()
        XCTAssertEqual(p.count, 64)
        // checksum of bytes 3...63 = 0x01
        XCTAssertEqual(Array(p.prefix(8)), [0x04, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00])
    }

    func testCommitPacket() {
        XCTAssertEqual(Array(EvisionProtocol.commit().prefix(4)), [0x04, 0x02, 0x00, 0x02])
    }

    func testStaticRedLightingPacket() {
        let p = EvisionProtocol.writeLighting(.init(mode: .staticColor, brightness: 4, speed: 2,
                                                    color: RGBColor(red: 255, green: 0, blue: 0)))
        XCTAssertEqual(Array(p[3...7]), [0x06, 0x15, 0x00, 0x00, 0x00])
        // profile, mode, brightness, 4-speed, reserved, multi, R(clamped), G, B, rate flag
        XCTAssertEqual(Array(p[8...17]), [0, 6, 4, 2, 0, 0, 0xF7, 0, 0, 8])
        XCTAssertEqual(p[28], 0xFF)
        let sum = p[3...].reduce(0) { $0 + Int($1) } & 0xFFFF
        XCTAssertEqual(Int(p[1]) | Int(p[2]) << 8, sum)
    }

    func testProfileOffsetAndRainbow() {
        let p = EvisionProtocol.writeLighting(.init(mode: .wave), profile: 2)
        XCTAssertEqual(p[5], 0x80)   // 2 * 0x40
        XCTAssertEqual(p[8], 2)
        XCTAssertEqual(p[13], 1)     // rainbow
    }

    func testParsesReadReply() {
        var reply = [UInt8](repeating: 0, count: 64)
        reply[0] = 0x04; reply[3] = 0x05
        reply.replaceSubrange(8...16, with: [0, 6, 3, 1, 0, 0, 0x10, 0x20, 0x30])
        let lighting = EvisionProtocol.parseLighting(reply: reply)
        XCTAssertEqual(lighting, .init(mode: .staticColor, brightness: 3, speed: 3,
                                       color: RGBColor(red: 0x10, green: 0x20, blue: 0x30)))
    }

    func testAckMatching() {
        XCTAssertTrue(EvisionProtocol.isAck([0x04, 0, 0, 0x06], for: 0x06))
        XCTAssertFalse(EvisionProtocol.isAck([0x03, 0, 0, 0x06], for: 0x06))   // volume knob report
    }

    func testProfileMapping() {
        let settings = KeyboardSettings(lighting: .wave(speed: 5), brightness: 1.0)
        XCTAssertEqual(EvoFoxRoninDriver.lighting(for: settings), .init(mode: .wave, brightness: 4, speed: 4))
        XCTAssertEqual(EvoFoxRoninDriver.lighting(for: KeyboardSettings(lighting: .off)).mode, .off)
    }
}
