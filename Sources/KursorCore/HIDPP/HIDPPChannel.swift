import Foundation

/// Well-known HID++ 2.0 feature IDs. Names follow the public libratbag / Solaar documentation.
public enum HIDPPFeature: UInt16, CaseIterable, Sendable {
    case root = 0x0000
    case featureSet = 0x0001
    case deviceInfo = 0x0003
    case deviceName = 0x0005
    case reset = 0x0020
    case reprogControlsV4 = 0x1B04
    case adjustableDPI = 0x2201
    case adjustableReportRate = 0x8060
    case colorLEDEffects = 0x8070
    case rgbEffects = 0x8071
    case onboardProfiles = 0x8100
    case mouseButtonSpy = 0x8110

    public var name: String {
        switch self {
        case .root: return "Root"
        case .featureSet: return "Feature set"
        case .deviceInfo: return "Device info"
        case .deviceName: return "Device name"
        case .reset: return "Reset"
        case .reprogControlsV4: return "Reprogrammable controls v4"
        case .adjustableDPI: return "Adjustable DPI"
        case .adjustableReportRate: return "Report rate"
        case .colorLEDEffects: return "Colour LED effects"
        case .rgbEffects: return "RGB effects"
        case .onboardProfiles: return "Onboard profiles"
        case .mouseButtonSpy: return "Mouse button spy"
        }
    }
}

/// Request/response channel to one HID++ device.
///
/// Calls are synchronous and serialised; run them off the main thread.
public final class HIDPPChannel: @unchecked Sendable {
    public let device: HIDDevice
    /// 0xFF for a mouse on a cable or Bluetooth; 1 to 6 for a mouse paired to a USB receiver.
    public private(set) var deviceIndex: UInt8
    /// Any value 1...15 identifies our requests; 0x0A is arbitrary.
    public let softwareID: UInt8 = 0x0A

    private final class Pending {
        let request: HIDPPMessage
        let semaphore = DispatchSemaphore(value: 0)
        var reply: HIDPPMessage?
        init(_ request: HIDPPMessage) { self.request = request }
    }

    private let callLock = NSLock()
    private let stateLock = NSLock()
    private var pending: Pending?
    private var featureIndexCache: [UInt16: UInt8] = [:]

    public init(device: HIDDevice, deviceIndex: UInt8 = 0xFF) throws {
        self.device = device
        self.deviceIndex = deviceIndex
        device.onInputReport = { [weak self] bytes in self?.receive(bytes) }
        device.acceptedReportIDs = [HIDPPMessage.shortReportID, HIDPPMessage.longReportID]
        try device.open()
    }

    /// Points the channel at another device behind the same receiver, and forgets cached features.
    public func use(deviceIndex: UInt8) {
        callLock.lock(); defer { callLock.unlock() }
        stateLock.lock(); featureIndexCache = [:]; stateLock.unlock()
        self.deviceIndex = deviceIndex
    }

    /// Messages the device sends on its own (software ID 0), such as button-spy events.
    /// Called on the device's HID queue.
    public var onNotification: ((HIDPPMessage) -> Void)?

    private func receive(_ bytes: [UInt8]) {
        guard let message = HIDPPMessage.decode(bytes) else { return }
        stateLock.lock()
        guard let waiting = pending, message.answers(waiting.request) else {
            stateLock.unlock()
            if message.softwareID == 0 { onNotification?(message) }
            return
        }
        waiting.reply = message
        pending = nil
        stateLock.unlock()
        waiting.semaphore.signal()
    }

    /// Sends one request and waits for its reply. Returns the reply's parameter bytes.
    @discardableResult
    public func call(featureIndex: UInt8, function: UInt8, params: [UInt8] = [],
                     timeout: TimeInterval = 1.0) throws -> [UInt8] {
        callLock.lock()
        defer { callLock.unlock() }

        let request = HIDPPMessage(deviceIndex: deviceIndex, featureIndex: featureIndex,
                                   function: function, softwareID: softwareID, params: params)
        let waiting = Pending(request)
        stateLock.lock(); pending = waiting; stateLock.unlock()

        do {
            try device.sendOutputReport(request.encoded())
        } catch {
            stateLock.lock(); pending = nil; stateLock.unlock()
            throw error
        }

        let result = waiting.semaphore.wait(timeout: .now() + timeout)
        stateLock.lock(); pending = nil; stateLock.unlock()

        guard result == .success, let reply = waiting.reply else { throw HIDPPError.timeout }
        if reply.isError { throw HIDPPError.device(code: reply.errorCode ?? 0) }
        return reply.params
    }

    // MARK: Root feature

    /// HID++ protocol version, e.g. (4, 2). Throws for HID++ 1.0-only devices.
    public func protocolVersion() throws -> (major: UInt8, minor: UInt8) {
        let reply = try call(featureIndex: 0x00, function: 0x1, params: [0, 0, 0x5A])
        guard reply.count >= 2 else { throw HIDPPError.badReply }
        return (reply[0], reply[1])
    }

    /// Index of a feature on this device, or nil if unsupported. Cached.
    public func featureIndex(of featureID: UInt16) throws -> UInt8? {
        if featureID == 0 { return 0 }
        stateLock.lock()
        let cached = featureIndexCache[featureID]
        stateLock.unlock()
        if let cached { return cached }

        let reply = try call(featureIndex: 0x00, function: 0x0,
                             params: [UInt8(featureID >> 8), UInt8(featureID & 0xFF)])
        guard let index = reply.first else { throw HIDPPError.badReply }
        guard index != 0 else { return nil }
        stateLock.lock(); featureIndexCache[featureID] = index; stateLock.unlock()
        return index
    }

    public func requireFeature(_ feature: HIDPPFeature) throws -> UInt8 {
        guard let index = try featureIndex(of: feature.rawValue) else {
            throw HIDPPError.featureNotSupported(feature.rawValue)
        }
        return index
    }

    /// Every feature the device reports, in index order.
    public func allFeatures() throws -> [(index: UInt8, id: UInt16)] {
        let setIndex = try requireFeature(.featureSet)
        let countReply = try call(featureIndex: setIndex, function: 0x0)
        guard let count = countReply.first else { throw HIDPPError.badReply }
        var features: [(UInt8, UInt16)] = [(0, 0x0000)]
        if count > 0 {
            for index in 1...count {
                let reply = try call(featureIndex: setIndex, function: 0x1, params: [index])
                guard reply.count >= 2 else { throw HIDPPError.badReply }
                features.append((index, UInt16(reply[0]) << 8 | UInt16(reply[1])))
            }
        }
        return features
    }

    /// The device's marketing name, read through feature 0x0005.
    public func deviceName() throws -> String {
        let index = try requireFeature(.deviceName)
        guard let length = try call(featureIndex: index, function: 0x0).first else { throw HIDPPError.badReply }
        var bytes: [UInt8] = []
        while bytes.count < Int(length) {
            let chunk = try call(featureIndex: index, function: 0x1, params: [UInt8(bytes.count)])
            let take = min(chunk.count, Int(length) - bytes.count)
            guard take > 0 else { break }
            bytes += chunk.prefix(take)
        }
        return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
