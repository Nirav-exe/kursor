import Foundation
import KursorCore

/// Runs sound-reactive lighting: listens to the Mac's audio while the active profile uses a
/// sound style, turns it into a colour per frame, and publishes levels for the dashboard meter.
@MainActor
final class SoundController: ObservableObject {
    @Published private(set) var levels: SoundLevels = .silent
    @Published private(set) var color = KursorCore.RGBColor(red: 0, green: 0, blue: 0)
    @Published private(set) var isListening = false
    @Published private(set) var problem: String?

    /// Called with each frame's colour (about 40 a second).
    var onColor: ((KursorCore.RGBColor) -> Void)?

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
            Task { @MainActor in self?.received(levels, color) }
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
        levels = .silent
    }

    private func received(_ levels: SoundLevels, _ color: KursorCore.RGBColor) {
        guard tap != nil else { return }
        onColor?(color)
        frame += 1
        if frame % 2 == 0 || levels.beat {   // the meter does not need every frame
            self.levels = levels
            self.color = color
        }
    }

    /// The analyser and colour engine, used from the audio queue; settings change from the main thread.
    final class Pipeline: @unchecked Sendable {
        private let lock = NSLock()
        private var analyser: SoundAnalyser?
        private var engine = SoundLightingEngine(style: .spectrum)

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
                return (levels, engine.color(for: levels))
            }
        }
    }
}
