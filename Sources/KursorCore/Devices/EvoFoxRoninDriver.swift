import Foundation

public enum EvoFoxError: Error, CustomStringConvertible {
    case noAck(command: UInt8)
    case badReply

    public var description: String {
        switch self {
        case .badReply:
            return "The keyboard sent a reply Kursor did not understand."
        case .noAck(let command):
            return String(format: "The keyboard did not acknowledge command 0x%02X.", command)
        }
    }
}

/// EvoFox Ronin wired keyboard (Evision controller, USB 0x320F:0x5055), and other keyboards
/// built on the same Evision controller.
///
/// Lighting settings are stored in the keyboard's own memory, so they survive unplugging.
/// Because each change is a memory write, Kursor only writes on a real change
/// (profile switch or edit), never per audio frame.
public final class EvoFoxRoninDriver: DeviceDriver, @unchecked Sendable {
    public let kind: DeviceKind = .keyboard
    public let displayName: String
    public let device: HIDDevice
    /// True for models tried on real hardware; others are shown as untested.
    public let isConfirmed: Bool

    private let callLock = NSLock()
    private let stateLock = NSLock()
    private var waitingCommand: UInt8?
    private var reply: [UInt8]?
    private let replySignal = DispatchSemaphore(value: 0)

    public init(device: HIDDevice) throws {
        self.device = device
        self.isConfirmed = KnownDevices.isConfirmed(vendorID: device.vendorID, productID: device.productID)
        self.displayName = device.productID == KnownDevices.evofoxRonin.productID || device.product == "Unknown"
            ? "EvoFox Ronin" : device.product
        device.onInputReport = { [weak self] bytes in self?.receive(bytes) }
        device.acceptedReportIDs = [EvisionProtocol.reportID]   // drops keystrokes and the volume knob
        try device.open()
    }

    /// Finds the keyboard's vendor (lighting) interface. Its lighting collection (page 0xFF1C)
    /// shares one IOHIDDevice with the typing collections (docs/probe-keyboard.txt), so opening
    /// it needs macOS Input Monitoring. `receive` keeps only lighting acknowledgements.
    public static func findDevice() -> HIDDevice? {
        DeviceFinder.evisionKeyboard()
    }

    /// Opens the EvoFox Ronin, or another Evision keyboard that passes the handshake: it must
    /// answer the read-capabilities command (a read, nothing is written) with a valid colour map.
    /// Keyboards that fail it are never sent a settings write.
    public static func connect() throws -> EvoFoxRoninDriver? {
        var firstError: Error?
        for candidate in DeviceFinder.evisionCandidates() {
            do {
                let driver = try EvoFoxRoninDriver(device: candidate)
                if driver.isConfirmed { return driver }
                if (try? driver.colorMapSize()) != nil { return driver }
                DeviceFinder.reject(candidate)
            } catch {
                firstError = firstError ?? error
            }
        }
        if let firstError { throw firstError }
        return nil
    }

    // MARK: Transport

    private func receive(_ bytes: [UInt8]) {
        stateLock.lock()
        guard let command = waitingCommand, EvisionProtocol.isAck(bytes, for: command) else {
            stateLock.unlock()   // e.g. report 0x03 from the volume knob
            return
        }
        reply = bytes
        waitingCommand = nil
        stateLock.unlock()
        replySignal.signal()
    }

    /// Sends one 64-byte command and waits for its acknowledgement.
    @discardableResult
    private func send(_ packet: [UInt8], timeout: TimeInterval = 0.35) throws -> [UInt8] {
        let command = packet[3]
        stateLock.lock(); waitingCommand = command; reply = nil; stateLock.unlock()
        do {
            try device.sendOutputReport(packet)
        } catch {
            // Some macOS HID stacks route vendor reports as feature reports.
            try device.sendFeatureReport(packet)
        }
        let result = replySignal.wait(timeout: .now() + timeout)
        stateLock.lock()
        let answer = reply
        waitingCommand = nil
        stateLock.unlock()
        guard result == .success, let answer else { throw EvoFoxError.noAck(command: command) }
        return answer
    }

    /// Runs begin, body, commit. Always commits so the keyboard never stays locked.
    @discardableResult
    private func transaction<T>(_ body: () throws -> T) throws -> T {
        callLock.lock()
        defer { callLock.unlock() }
        try send(EvisionProtocol.begin())
        Thread.sleep(forTimeInterval: 0.01)
        do {
            let value = try body()
            Thread.sleep(forTimeInterval: 0.01)
            try send(EvisionProtocol.commit())
            Thread.sleep(forTimeInterval: 0.015)
            return value
        } catch {
            _ = try? send(EvisionProtocol.commit())
            throw error
        }
    }

    // MARK: Live per-key colour (RAM only)

    /// The number of LED indexes in the keyboard's colour map.
    public func colorMapSize() throws -> Int {
        callLock.lock()
        defer { callLock.unlock() }
        let reply = try send(EvisionProtocol.readCapabilities())
        guard let size = EvisionProtocol.parseCapabilities(reply: reply) else { throw EvoFoxError.badReply }
        return size
    }

    /// Shows one frame of per-key colour. `colors[i]` is LED index i
    /// (see `EvisionProtocol.ledIndex(column:row:)`).
    public func showDirect(_ colors: [RGBColor], mapSize: Int) throws {
        callLock.lock()
        defer { callLock.unlock() }
        for packet in EvisionProtocol.directColorPackets(colors, mapSize: mapSize) { try send(packet) }
    }

    public func keepDirectAlive() throws {
        callLock.lock()
        defer { callLock.unlock() }
        try send(EvisionProtocol.directKeepAlive())
    }

    /// Hands the lights back to the keyboard's stored effect.
    public func endDirect() throws {
        callLock.lock()
        defer { callLock.unlock() }
        try send(EvisionProtocol.endDirect())
    }

    // MARK: Lighting

    public func setLighting(_ lighting: EvisionProtocol.Lighting, profile: Int = 0) throws {
        try transaction { try send(EvisionProtocol.writeLighting(lighting, profile: profile)) }
    }

    public func readLighting(profile: Int = 0) throws -> EvisionProtocol.Lighting? {
        try transaction {
            EvisionProtocol.parseLighting(reply: try send(EvisionProtocol.readLighting(profile: profile)))
        }
    }

    public func setStaticColor(_ color: RGBColor, brightness: Int = 3) throws {
        try setLighting(.init(mode: .staticColor, brightness: brightness, color: color))
    }

    /// Converts a Kursor profile's keyboard settings to the keyboard's onboard lighting.
    public static func lighting(for settings: KeyboardSettings) -> EvisionProtocol.Lighting {
        let level = Int((min(max(settings.brightness, 0), 1) * 4).rounded())
        switch settings.lighting {
        case .off:
            return .init(mode: .off, brightness: 0)
        case .staticColor(let color):
            return .init(mode: .staticColor, brightness: level, color: color)
        case .wave(let speed):
            return .init(mode: .wave, brightness: level, speed: min(max(speed - 1, 0), 4))
        case .onboardEffect(let index):
            return .init(mode: EvisionProtocol.Mode(rawValue: UInt8(clamping: index)) ?? .wave, brightness: level)
        case .soundReactive:
            // Live sound mode is driven by Kursor's audio engine (next milestone).
            // Until then, use the keyboard's own spectrum effect.
            return .init(mode: .spectrum, brightness: level)
        }
    }

    public func apply(_ profile: Profile) throws {
        try setLighting(Self.lighting(for: profile.keyboard))
    }
}
