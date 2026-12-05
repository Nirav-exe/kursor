import Foundation
import KursorCore

/// Runs sound-reactive lighting: listens to the Mac's audio while the active profile uses a
/// sound style, turns it into a colour per frame, and publishes levels for the dashboard meter.
@MainActor
final class SoundController: ObservableObject {
    /// Levels and colour together, so each meter update is one SwiftUI change, not two.
    struct Meter: Equatable {
        var levels: SoundLevels = .silent
        var color = KursorCore.RGBColor(red: 0, green: 0, blue: 0)
    }
    @Published private(set) var meter = Meter()
    @Published private(set) var isListening = false
    @Published private(set) var problem: String?

    /// The dashboard meter sets this while it is on screen; otherwise levels are not published,
    /// so no SwiftUI work happens while the window is closed.
    var meterVisible = false

    /// Called with each frame's levels and colour when they change (up to about 40 a second).
    var onFrame: ((SoundLevels, KursorCore.RGBColor) -> Void)?

    private var tap: SystemAudioTap?
    private let pipeline = Pipeline()
    private var frame = 0

    /// Starts listening with this style, or stops when `style` is nil.
    func configure(style: SoundStyle?, brightness: Double) {
        guard let style else { stop(); return }
        pipeline.set(style: style, brightness: brightness)
        guard tap == nil else { return }
        let pipeline = self.pipeline
        let tap = SystemAudioTap { [weak self] samples, rate in
            guard let (levels, color) = pipeline.process(samples, sampleRate: rate) else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.received(levels, color) } }
        }
        do {
            try tap.start()
            self.tap = tap
            isListening = true
            problem = nil
        } catch {
            isListening = false
            problem = "Could not listen to the Mac's sound: \(error)"
        }
    }

    private func stop() {
        tap?.stop()
        tap = nil
        isListening = false
        meter = Meter()
    }

    private func received(_ levels: SoundLevels, _ color: KursorCore.RGBColor) {
        guard tap != nil else { return }
        onFrame?(levels, color)
        guard meterVisible else { return }
        frame += 1
        if frame % 3 == 0 || levels.beat {   // about 13 updates a second is plenty for the meter
            meter = Meter(levels: levels, color: color)
        }
    }

    /// The analyser and colour engine, used from the audio queue; settings change from the main thread.
    final class Pipeline: @unchecked Sendable {
        private let lock = NSLock()
        private var analyser: SoundAnalyser?
        private var engine = SoundLightingEngine(style: .spectrum)
        private var lastLevels = SoundLevels.silent
        private var lastColor: KursorCore.RGBColor?

        func set(style: SoundStyle, brightness: Double) {
            lock.withLock {
                engine.style = style
                engine.brightness = brightness
            }
        }

        func process(_ samples: UnsafeBufferPointer<Float>, sampleRate: Double) -> (SoundLevels, KursorCore.RGBColor)? {
            lock.withLock {
                if analyser?.sampleRate != sampleRate { analyser = SoundAnalyser(sampleRate: sampleRate) }
                guard let levels = analyser?.process(samples) else { return nil }
                let color = engine.color(for: levels)
                // During silence nothing changes: skip the hop to the main thread and the USB write.
                if levels == lastLevels && color == lastColor { return nil }
                lastLevels = levels
                lastColor = color
                return (levels, color)
            }
        }
    }
}
