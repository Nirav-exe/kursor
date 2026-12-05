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
        let last = all.last!
        XCTAssertEqual([last.bass, last.mid, last.treble, last.loudness], [0, 0, 0, 0])
        XCTAssertTrue(last.spectrum.allSatisfy { $0 == 0 })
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

final class SpectrumTests: XCTestCase {
    func testLowToneLightsLowBandsOnly() {
        let analyser = SoundAnalyser(sampleRate: 48_000)
        let samples = (0..<24_000).map { 0.5 * Float(sin(2 * .pi * 100 * Double($0) / 48_000)) }
        let s = analyser.process(samples)!.spectrum
        XCTAssertEqual(s.count, SoundAnalyser.spectrumBands)
        XCTAssertGreaterThan(s[0...3].max()!, 0.8)
        XCTAssertLessThan(s[10...].max()!, 0.3)
    }
}

final class KeyboardVisualizerTests: XCTestCase {
    typealias C = KursorCore.RGBColor
    func lit(_ c: C) -> Bool { max(c.red, c.green, c.blue) > 20 }
    func at(_ colors: [C], _ column: Int, _ row: Int) -> C { colors[EvisionProtocol.ledIndex(column: column, row: row)] }

    func testColumnsComeFromMapSize() {
        XCTAssertEqual(KeyboardVisualizer(mapSize: 128, style: .spectrum).columns, 16)
    }

    func testHeightsSpreadLowBandsLeft() {
        var spectrum = [Float](repeating: 0, count: 16)
        spectrum[0] = 1
        let h = KeyboardVisualizer.heights(spectrum: spectrum, columns: 16)
        XCTAssertEqual(h[0], 6)
        XCTAssertEqual(h[15], 0)
    }

    func testBassBarRisesFromTheBottomOnTheLeft() {
        var v = KeyboardVisualizer(mapSize: 128, style: .spectrum)
        var spectrum = [Float](repeating: 0, count: 16)
        spectrum[0] = 0.5   // half height: 3 rows
        let colors = v.frame(SoundLevels(bass: 1, mid: 0, treble: 0, loudness: 1, beat: false, spectrum: spectrum))
        XCTAssertTrue(lit(at(colors, 0, 5)), "bottom row lit")
        XCTAssertTrue(lit(at(colors, 0, 3)))
        XCTAssertFalse(lit(at(colors, 0, 0)), "top row dark")
        XCTAssertFalse(lit(at(colors, 15, 5)), "treble column dark")
        XCTAssertGreaterThan(at(colors, 0, 5).green, at(colors, 0, 5).red, "bottom is green")
    }

    func testNoteFallsSlowlyAfterThePeak() {
        var v = KeyboardVisualizer(mapSize: 128, style: .spectrum)
        var loud = [Float](repeating: 0, count: 16); loud[0] = 1
        _ = v.frame(SoundLevels(bass: 1, mid: 0, treble: 0, loudness: 1, beat: false, spectrum: loud))
        let after = v.frame(SoundLevels(bass: 0, mid: 0, treble: 0, loudness: 0, beat: false,
                                        spectrum: [Float](repeating: 0, count: 16)))
        XCTAssertTrue(lit(at(after, 0, 0)), "the white note stays near the top for a moment")
    }

    func testFrameCoversTheWholeMap() {
        var v = KeyboardVisualizer(mapSize: 128, style: .ripple)
        XCTAssertEqual(v.frame(.silent).count, 128)
    }

    func testBlankIndexIsNeverLit() {
        var v = KeyboardVisualizer(mapSize: 128, style: .pulse)
        let colors = v.frame(SoundLevels(bass: 1, mid: 1, treble: 1, loudness: 1, beat: true))
        XCTAssertEqual(colors[6], C(red: 0, green: 0, blue: 0))
    }
}

final class DirectPacketTests: XCTestCase {
    func testDirectPacketsCoverMapInChunks() {
        let packets = EvisionProtocol.directColorPackets([KursorCore.RGBColor](repeating: .white, count: 128), mapSize: 128)
        XCTAssertEqual(packets.count, 7)   // 384 bytes / 56
        XCTAssertEqual(packets[0][3], 0x12)
        XCTAssertEqual(packets[0][4], 56)
        XCTAssertEqual(packets[1][5], 56)   // offset of the second chunk
        XCTAssertEqual(Int(packets.last![4]), 384 - 6 * 56)
    }

    func testCapabilitiesParse() {
        var reply = [UInt8](repeating: 0, count: 64)
        reply[0] = 0x04; reply[3] = 0x03; reply[8] = 0xAA; reply[9] = 0x55; reply[13] = 128
        XCTAssertEqual(EvisionProtocol.parseCapabilities(reply: reply), 128)
        reply[8] = 0
        XCTAssertNil(EvisionProtocol.parseCapabilities(reply: reply))
    }
}
