import XCTest
@testable import KursorCore

final class HSBColorTests: XCTestCase {
    func testPrimariesToHex() {
        XCTAssertEqual(HSBColor(hue: 0, saturation: 1, brightness: 1).rgb.hex, "#FF0000")
        XCTAssertEqual(HSBColor(hue: 1.0 / 3, saturation: 1, brightness: 1).rgb.hex, "#00FF00")
        XCTAssertEqual(HSBColor(hue: 2.0 / 3, saturation: 1, brightness: 1).rgb.hex, "#0000FF")
        XCTAssertEqual(HSBColor(hue: 0.5, saturation: 0, brightness: 1).rgb.hex, "#FFFFFF")
        XCTAssertEqual(HSBColor(hue: 0, saturation: 1, brightness: 0).rgb.hex, "#000000")
        XCTAssertEqual(HSBColor(hue: 1, saturation: 1, brightness: 1).rgb.hex, "#FF0000")
    }

    func testRoundTrip() {
        for hex in ["#FF4D54", "#4285FF", "#FF8000", "#00C8FF", "#A05CFF", "#123456", "#808080"] {
            let rgb = RGBColor(hex: hex)!
            XCTAssertEqual(HSBColor(rgb).rgb, rgb, hex)
        }
    }
}
