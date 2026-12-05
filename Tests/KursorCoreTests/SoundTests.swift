import XCTest
@testable import KursorCore

final class SoundAnalyserTests: XCTestCase {
    let rate = 48_000.0

    func sine(_ hz: Double, seconds: Double, amplitude: Float = 0.5) -> [Float] {
        (0..<Int(rate * seconds)).map { amplitude * Float(sin(2 * .pi * hz * Double($0) / rate)) }
    }

    func levels(_ samples: [Float], chunk: Int = 512) -> [SoundLevels] {
        let analyser = SoundAnalyser(sampleRate: rate)
        return stride(from: 0, to: samples.count, by: chunk).compactMap {
            analyser.process(Array(samples[$0..<min($0 + chunk, samples.count)]))
        }
    }

    func testLowToneIsBass() {
        let last = levels(sine(80, seconds: 0.5)).last!
        XCTAssertGreaterThan(last.bass, 0.8)
        XCTAssertLessThan(last.treble, 0.3)
    }

    func testHighToneIsTreble() {
        let last = levels(sine(5000, seconds: 0.5)).last!
        XCTAssertGreaterThan(last.treble, 0.8)
        XCTAssertLessThan(last.bass, 0.3)
    }

    func testFullScaleSineIsAboutOne() {
        let analyser = SoundAnalyser(sampleRate: rate)
        let amps = analyser.bandAmplitudes(Array(sine(1000, seconds: 0.1, amplitude: 1).prefix(1024)))
        XCTAssertEqual(amps[1], 1, accuracy: 0.25)
    }

    func testSilenceIsDarkWithNoBeats() {
        let all = levels([Float](repeating: 0, count: 48_000))
        XCTAssertFalse(all.contains { $0.beat })
        XCTAssertEqual(all.last, .silent)
    }

    func testKicksAreBeats() {
        // Four kicks: 100 ms of 60 Hz, then 400 ms of quiet.
        var samples: [Float] = []
        for _ in 0..<4 {
            samples += sine(60, seconds: 0.1, amplitude: 0.8)
            samples += [Float](repeating: 0, count: Int(rate * 0.4))
        }
        XCTAssertEqual(levels(samples).filter(\.beat).count, 4)
    }

    func testSteadyToneIsOneBeatNotMany() {
        XCTAssertLessThanOrEqual(levels(sine(60, seconds: 2)).filter(\.beat).count, 1)
    }

    func testChunkSizeDoesNotMatter() {
        let samples = sine(200, seconds: 0.3)
        XCTAssertEqual(levels(samples, chunk: 100).last, levels(samples, chunk: 4096).last)
    }
}

final class SoundLightingEngineTests: XCTestCase {
    func brightest(_ c: KursorCore.RGBColor) -> UInt8 { max(c.red, c.green, c.blue) }

    func testSilenceStaysDimButOn() {
        for style in SoundStyle.allCases {
            var engine = SoundLightingEngine(style: style)
            let c = engine.color(for: .silent)
            XCTAssertLessThanOrEqual(brightest(c), 20, "\(style)")
            XCTAssertGreaterThan(brightest(c), 0, "\(style)")
        }
    }

    func testPulseFollowsLoudness() {
        var engine = SoundLightingEngine(style: .pulse)
        let quiet = engine.color(for: SoundLevels(bass: 0, mid: 0, treble: 0, loudness: 0.2, beat: false))
        let loud = engine.color(for: SoundLevels(bass: 0, mid: 0, treble: 0, loudness: 0.9, beat: false))
        XCTAssertGreaterThan(brightest(loud), brightest(quiet))
    }

    func testSpectrumBassIsRed() {
        var engine = SoundLightingEngine(style: .spectrum)
        let c = engine.color(for: SoundLevels(bass: 1, mid: 0.1, treble: 0.1, loudness: 1, beat: false))
        XCTAssertEqual(c.red, 255)
        XCTAssertLessThan(c.blue, 40)
    }

    func testSpectrumTrebleIsBlue() {
        var engine = SoundLightingEngine(style: .spectrum)
        let c = engine.color(for: SoundLevels(bass: 0.1, mid: 0.1, treble: 1, loudness: 1, beat: false))
        XCTAssertEqual(c.blue, 255)
        XCTAssertLessThan(c.red, 40)
    }

    func testRippleFlashesOnBeatThenFades() {
        var engine = SoundLightingEngine(style: .ripple)
        let hit = SoundLevels(bass: 1, mid: 0, treble: 0, loudness: 1, beat: true)
        let flash = engine.color(for: hit)
        XCTAssertEqual(brightest(flash), 255)
        var c = flash
        for _ in 0..<10 { c = engine.color(for: .silent) }
        XCTAssertLessThan(brightest(c), 100)
        let next = engine.color(for: hit)
        XCTAssertNotEqual(next, flash, "each beat moves to a new colour")
    }

    func testBrightnessScalesOutput() {
        var engine = SoundLightingEngine(style: .pulse, brightness: 0.5)
        let c = engine.color(for: SoundLevels(bass: 0, mid: 0, treble: 0, loudness: 1, beat: true))
        XCTAssertEqual(Int(brightest(c)), 128, accuracy: 2)
    }
}
