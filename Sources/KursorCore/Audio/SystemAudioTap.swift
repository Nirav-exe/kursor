import AudioToolbox
import CoreAudio
import Foundation

public enum AudioTapError: Error, CustomStringConvertible {
    case coreAudio(String, OSStatus)
    case unsupportedFormat

    public var description: String {
        switch self {
        case .coreAudio(let step, let status): return "\(step) failed (OSStatus \(status))"
        case .unsupportedFormat: return "the system audio format is not 32-bit float"
        }
    }
}

/// Listens to everything the Mac plays, through a Core Audio process tap (macOS 14.2+).
/// macOS asks the user once for "System Audio Recording" permission; without it the tap
/// delivers silence. Nothing is recorded: each buffer is handed to `onSamples` and dropped.
public final class SystemAudioTap: @unchecked Sendable {
    /// Mono samples, and the sample rate. Called on a private audio queue.
    public typealias Handler = (UnsafeBufferPointer<Float>, Double) -> Void

    private let onSamples: Handler
    private let queue = DispatchQueue(label: "kursor.audio", qos: .userInteractive)
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var mono: [Float] = []

    public init(onSamples: @escaping Handler) {
        self.onSamples = onSamples
    }

    deinit { stop() }

    public var isRunning: Bool { procID != nil }

    public func start() throws {
        guard !isRunning else { return }
        do { try startTap() } catch { stop(); throw error }
    }

    private func startTap() throws {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.name = "Kursor sound-reactive lighting"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try check("Create audio tap", AudioHardwareCreateProcessTap(description, &tapID))

        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        try check("Read tap format", AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &format))
        guard format.mFormatID == kAudioFormatLinearPCM, format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32 else { throw AudioTapError.unsupportedFormat }
        let sampleRate = format.mSampleRate
        let channels = Int(max(format.mChannelsPerFrame, 1))
        let interleaved = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0

        let outputUID = try Self.defaultOutputUID()
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Kursor Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true,
                                               kAudioSubTapUIDKey: description.uuid.uuidString]],
        ]
        try check("Create aggregate device",
                  AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID))

        try check("Add audio callback", AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, queue) {
            [weak self] _, input, _, _, _ in
            self?.receive(input, channels: channels, interleaved: interleaved, sampleRate: sampleRate)
        })
        try check("Start audio", AudioDeviceStart(aggregateID, procID))
    }

    public func stop() {
        if let procID {
            AudioDeviceStop(aggregateID, procID)
            AudioDeviceDestroyIOProcID(aggregateID, procID)
            self.procID = nil
        }
        if aggregateID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = kAudioObjectUnknown
        }
    }

    /// Mixes the tap's channels down to mono and passes them on.
    private func receive(_ input: UnsafePointer<AudioBufferList>, channels: Int, interleaved: Bool, sampleRate: Double) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let first = buffers.first, let firstData = first.mData else { return }
        if interleaved {
            let perFrame = Int(max(first.mNumberChannels, 1))
            let frames = Int(first.mDataByteSize) / (4 * perFrame)
            let samples = firstData.assumingMemoryBound(to: Float.self)
            if mono.count != frames { mono = [Float](repeating: 0, count: frames) }
            for f in 0..<frames {
                var sum: Float = 0
                for c in 0..<perFrame { sum += samples[f * perFrame + c] }
                mono[f] = sum / Float(perFrame)
            }
        } else {
            let frames = Int(first.mDataByteSize) / 4
            if mono.count != frames { mono = [Float](repeating: 0, count: frames) }
            for i in 0..<frames { mono[i] = 0 }
            var used: Float = 0
            for buffer in buffers {
                guard let data = buffer.mData, Int(buffer.mDataByteSize) / 4 >= frames else { continue }
                let samples = data.assumingMemoryBound(to: Float.self)
                for i in 0..<frames { mono[i] += samples[i] }
                used += 1
            }
            if used > 1 { for i in 0..<frames { mono[i] /= used } }
        }
        _ = channels
        mono.withUnsafeBufferPointer { onSamples($0, sampleRate) }
    }

    private static func defaultOutputUID() throws -> String {
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        try check("Find sound output", AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),
                                                                  &address, 0, nil, &size, &device))
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        address.mSelector = kAudioDevicePropertyDeviceUID
        try check("Read sound output ID", AudioObjectGetPropertyData(device, &address, 0, nil, &size, &uid))
        guard let uid else { throw AudioTapError.coreAudio("Read sound output ID", -1) }
        return uid.takeRetainedValue() as String
    }
}

private func check(_ step: String, _ status: OSStatus) throws {
    guard status == noErr else { throw AudioTapError.coreAudio(step, status) }
}
