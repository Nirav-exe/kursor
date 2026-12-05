import Accelerate
import Foundation

/// How loud the music is right now, split into bands. Every value is 0...1, scaled to the
/// loudest the music has been lately, so quiet songs still move the lights.
public struct SoundLevels: Equatable, Sendable {
    public var bass: Float
    public var mid: Float
    public var treble: Float
    public var loudness: Float
    /// True on the frame a kick or other bass hit starts.
    public var beat: Bool
    /// Finer bands, low to high (log-spaced, 40 Hz to 16 kHz), each 0...1. Drives the
    /// keyboard's equaliser columns.
    public var spectrum: [Float]

    public init(bass: Float, mid: Float, treble: Float, loudness: Float, beat: Bool, spectrum: [Float] = []) {
        self.bass = bass
        self.mid = mid
        self.treble = treble
        self.loudness = loudness
        self.beat = beat
        self.spectrum = spectrum
    }

    public static let silent = SoundLevels(bass: 0, mid: 0, treble: 0, loudness: 0, beat: false)
}

/// Turns a stream of mono samples into `SoundLevels`, one per frame (1024 samples, about
/// 21 ms at 48 kHz). Not thread-safe: feed it from one queue.
public final class SoundAnalyser {
    public let sampleRate: Double
    public let frameSize: Int

    /// Band edges in Hz: bass, mid, treble.
    static let bands: [(low: Double, high: Double)] = [(30, 250), (250, 2000), (2000, 12000)]
    /// Below this RMS the input counts as silence.
    static let silenceRMS: Float = 0.0005

    private let log2n: vDSP_Length
    private let setup: FFTSetup
    private let window: [Float]
    // Buffers are allocated once, so analysing a frame allocates nothing.
    private var frame: [Float]
    private var filled = 0
    private var windowed: [Float]
    private var real: [Float]
    private var imag: [Float]
    private var power: [Float]
    private let bandBins: [ClosedRange<Int>]
    /// Number of fine spectrum bands.
    public static let spectrumBands = 16
    private let spectrumBins: [ClosedRange<Int>]
    private var spectrumPeaks = [Float](repeating: 0.02, count: SoundAnalyser.spectrumBands)
    private var spectrumSmoothed = [Float](repeating: 0, count: SoundAnalyser.spectrumBands)
    private var peaks: [Float] = [0.02, 0.02, 0.02]
    private var smoothed: [Float] = [0, 0, 0]
    private var loudnessPeak: Float = 0.01
    private var loudnessSmoothed: Float = 0
    private var bassAverage: Float = 0
    private var framesSinceBeat = 1000

    public init(sampleRate: Double, frameSize: Int = 1024) {
        precondition(frameSize > 0 && frameSize & (frameSize - 1) == 0, "frameSize must be a power of two")
        self.sampleRate = sampleRate
        self.frameSize = frameSize
        self.log2n = vDSP_Length(log2(Double(frameSize)))
        self.setup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        self.window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: frameSize, isHalfWindow: false)
        let half = frameSize / 2
        frame = [Float](repeating: 0, count: frameSize)
        windowed = [Float](repeating: 0, count: frameSize)
        real = [Float](repeating: 0, count: half)
        imag = [Float](repeating: 0, count: half)
        power = [Float](repeating: 0, count: half)
        let binWidth = sampleRate / Double(frameSize)
        bandBins = Self.bands.map { band in
            let lo = max(1, Int((band.low / binWidth).rounded(.down)))
            let hi = max(lo, min(half - 1, Int((band.high / binWidth).rounded(.up))))
            return lo...hi
        }
        let top = min(16_000, sampleRate / 2 * 0.95)
        spectrumBins = (0..<Self.spectrumBands).map { i in
            let low = 40 * pow(top / 40, Double(i) / Double(Self.spectrumBands))
            let high = 40 * pow(top / 40, Double(i + 1) / Double(Self.spectrumBands))
            let lo = max(1, Int((low / binWidth).rounded(.down)))
            let hi = max(lo, min(half - 1, Int((high / binWidth).rounded(.down))))
            return lo...hi
        }
    }

    deinit { vDSP_destroy_fftsetup(setup) }

    /// Adds samples. Returns the levels of the newest frame completed, or nil if none was.
    public func process(_ samples: UnsafeBufferPointer<Float>) -> SoundLevels? {
        var latest: SoundLevels?
        var offset = 0
        while offset < samples.count {
            let take = min(frameSize - filled, samples.count - offset)
            frame.withUnsafeMutableBufferPointer { dst in
                _ = UnsafeMutableBufferPointer(rebasing: dst[filled..<(filled + take)])
                    .initialize(from: UnsafeBufferPointer(rebasing: samples[offset..<(offset + take)]))
            }
            filled += take
            offset += take
            if filled == frameSize {
                latest = analyse()
                filled = 0
            }
        }
        return latest
    }

    public func process(_ samples: [Float]) -> SoundLevels? {
        samples.withUnsafeBufferPointer { process($0) }
    }

    /// Band amplitudes of one frame, where a full-scale sine in a band gives about 1.
    func bandAmplitudes(_ samples: [Float]) -> [Float] {
        frame = samples
        return bandAmplitudes()
    }

    private func bandAmplitudes() -> [Float] {
        let half = frameSize / 2
        vDSP.multiply(frame, window, result: &windowed)
        real.withUnsafeMutableBufferPointer { rp in
            imag.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                windowed.withUnsafeBytes { raw in
                    vDSP_ctoz(raw.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half))
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                power.withUnsafeMutableBufferPointer { pp in
                    vDSP_zvmags(&split, 1, pp.baseAddress!, 1, vDSP_Length(half))
                }
            }
        }
        let fullScale = Float(frameSize) / 2   // zrip doubles; Hann halves
        return bandBins.map { amplitude(of: $0, fullScale: fullScale) }
    }

    private func amplitude(of bins: ClosedRange<Int>, fullScale: Float) -> Float {
        var sum: Float = 0
        power.withUnsafeBufferPointer { p in
            vDSP_sve(p.baseAddress! + bins.lowerBound, 1, &sum, vDSP_Length(bins.count))
        }
        return sqrt(sum) / fullScale
    }

    /// Fine bands from the FFT already in `power`, scaled like the main bands.
    private func updateSpectrum() {
        let fullScale = Float(frameSize) / 2
        for i in spectrumBins.indices {
            let a = amplitude(of: spectrumBins[i], fullScale: fullScale)
            spectrumPeaks[i] = max(a, max(spectrumPeaks[i] * 0.997, 0.02))
            spectrumSmoothed[i] = Self.smooth(spectrumSmoothed[i], toward: min(a / spectrumPeaks[i], 1))
        }
    }

    private func analyse() -> SoundLevels {
        let rms = vDSP.rootMeanSquare(frame)
        framesSinceBeat += 1
        guard rms >= Self.silenceRMS else {
            for i in smoothed.indices { smoothed[i] *= 0.75 }
            loudnessSmoothed *= 0.75
            bassAverage *= 0.95
            for i in spectrumSmoothed.indices { spectrumSmoothed[i] *= 0.75; if spectrumSmoothed[i] < 0.001 { spectrumSmoothed[i] = 0 } }
            for i in smoothed.indices where smoothed[i] < 0.001 { smoothed[i] = 0 }
            if loudnessSmoothed < 0.001 { loudnessSmoothed = 0 }
            return SoundLevels(bass: smoothed[0], mid: smoothed[1], treble: smoothed[2],
                               loudness: loudnessSmoothed, beat: false, spectrum: spectrumSmoothed)
        }

        let amplitudes = bandAmplitudes()
        updateSpectrum()
        for i in amplitudes.indices {
            // Peaks fall slowly (about half in 5 s) so the scale follows the song's volume.
            peaks[i] = max(amplitudes[i], max(peaks[i] * 0.997, 0.02))
            smoothed[i] = Self.smooth(smoothed[i], toward: min(amplitudes[i] / peaks[i], 1))
        }
        loudnessPeak = max(rms, max(loudnessPeak * 0.997, 0.01))
        loudnessSmoothed = Self.smooth(loudnessSmoothed, toward: min(rms / loudnessPeak, 1))

        // A beat: bass well above its recent average, at most about 6 a second.
        let bass = amplitudes[0]
        let beat = framesSinceBeat >= 8 && bass > 0.02 && bass > bassAverage * 1.5
        if beat {
            framesSinceBeat = 0
            bassAverage = bass   // a held note is one beat, not a string of them
        } else {
            bassAverage += (bass - bassAverage) * 0.05
        }

        return SoundLevels(bass: smoothed[0], mid: smoothed[1], treble: smoothed[2],
                           loudness: loudnessSmoothed, beat: beat, spectrum: spectrumSmoothed)
    }

    /// Rises fast, falls slower, so lights snap on and fade out.
    static func smooth(_ current: Float, toward target: Float) -> Float {
        current + (target - current) * (target > current ? 0.7 : 0.25)
    }
}
