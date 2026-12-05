import XCTest
@testable import KursorCore

final class ColorLEDEffectsTests: XCTestCase {
    func testFixedColour() {
        let params = ColorLEDEffects.setZoneEffectParams(zone: 1, effect: .fixed(RGBColor(red: 0, green: 200, blue: 255)), persist: true)
        XCTAssertEqual(params.count, 13)
        XCTAssertEqual(params, [1, 0x01, 0, 200, 255, 0, 0, 0, 0, 0, 0, 0, 1])
    }

    func testBreathing() {
        let params = ColorLEDEffects.setZoneEffectParams(zone: 0, effect: .breathing(.red, periodMs: 4000, intensity: 50), persist: false)
        // zone, mode 0x0A, R G B, period 0x0FA0 BE, waveform 0, intensity 50, padding, persist 0
        XCTAssertEqual(params, [0, 0x0A, 255, 30, 30, 0x0F, 0xA0, 0, 50, 0, 0, 0, 0])
    }

    func testCycleFullIntensityIsZero() {
        let params = ColorLEDEffects.setZoneEffectParams(zone: 0, effect: .cycle(periodMs: 10000, intensity: 100), persist: true)
        XCTAssertEqual(params, [0, 0x03, 0, 0, 0, 0, 0, 0x27, 0x10, 0, 0, 0, 1])
    }

    func testOff() {
        XCTAssertEqual(ColorLEDEffects.setZoneEffectParams(zone: 2, effect: .off, persist: true),
                       [2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
    }

    func testMatchKeyboard() {
        let mouse = MouseSettings(lighting: .matchKeyboard)
        XCTAssertEqual(G502Driver.effect(for: mouse, keyboard: KeyboardSettings(lighting: .staticColor(.cyan))), .fixed(.cyan))
        XCTAssertEqual(G502Driver.effect(for: mouse, keyboard: KeyboardSettings(lighting: .off)), .off)
        XCTAssertEqual(G502Driver.effect(for: mouse, keyboard: KeyboardSettings(lighting: .wave(speed: 3), brightness: 1)), .cycle(intensity: 100))
    }
}

final class ColorLEDSoftwareControlTests: XCTestCase {
    func testSoftwareControlParams() {
        XCTAssertEqual(ColorLEDEffects.setSoftwareControlParams(true), [0x01])
        XCTAssertEqual(ColorLEDEffects.setSoftwareControlParams(false), [0x00])
    }
}
