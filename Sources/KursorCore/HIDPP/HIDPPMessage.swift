import Foundation

/// A Logitech HID++ 2.0 message.
///
/// Wire format (long report, 20 bytes):
/// `[0x11, deviceIndex, featureIndex, (function << 4) | softwareID, params × 16]`
/// A wired mouse answers on device index 0xFF.
public struct HIDPPMessage: Equatable, Sendable {
    public static let shortReportID: UInt8 = 0x10
    public static let longReportID: UInt8 = 0x11
    public static let shortLength = 7
    public static let longLength = 20
    /// Feature index used by HID++ 2.0 error replies.
    public static let errorFeatureIndex: UInt8 = 0xFF
    /// Sub-ID used by HID++ 1.0 error replies.
    public static let legacyErrorSubID: UInt8 = 0x8F

    public var reportID: UInt8
    public var deviceIndex: UInt8
    public var featureIndex: UInt8
    public var function: UInt8
    public var softwareID: UInt8
    public var params: [UInt8]

    public init(reportID: UInt8 = HIDPPMessage.longReportID, deviceIndex: UInt8, featureIndex: UInt8,
                function: UInt8, softwareID: UInt8, params: [UInt8] = []) {
        self.reportID = reportID
        self.deviceIndex = deviceIndex
        self.featureIndex = featureIndex
        self.function = function & 0x0F
        self.softwareID = softwareID & 0x0F
        self.params = params
    }

    /// The byte that carries function and software ID together.
    public var functionAndSoftwareID: UInt8 { (function << 4) | softwareID }

    /// Encodes to a full report, padded or truncated to the report's fixed length.
    public func encoded() -> [UInt8] {
        let length = reportID == Self.shortReportID ? Self.shortLength : Self.longLength
        var bytes = [reportID, deviceIndex, featureIndex, functionAndSoftwareID]
        bytes += params.prefix(length - 4)
        bytes += Array(repeating: 0, count: length - bytes.count)
        return bytes
    }

    /// Decodes an incoming report. Returns nil for anything that is not HID++.
    public static func decode(_ bytes: [UInt8]) -> HIDPPMessage? {
        guard bytes.count >= 4, bytes[0] == shortReportID || bytes[0] == longReportID else { return nil }
        return HIDPPMessage(reportID: bytes[0], deviceIndex: bytes[1], featureIndex: bytes[2],
                            function: bytes[3] >> 4, softwareID: bytes[3] & 0x0F,
                            params: Array(bytes.dropFirst(4)))
    }

    // MARK: Errors

    /// True for a HID++ 2.0 (0xFF) or HID++ 1.0 (0x8F) error reply.
    public var isError: Bool {
        featureIndex == Self.errorFeatureIndex || featureIndex == Self.legacyErrorSubID
    }

    /// For an error reply: the feature index and function byte of the request that failed.
    /// In an error reply, byte 3 holds the failed feature index, so it was decoded as function/softwareID.
    public var failedRequest: (featureIndex: UInt8, functionAndSoftwareID: UInt8)? {
        guard isError, let first = params.first else { return nil }
        return (functionAndSoftwareID, first)
    }

    public var errorCode: UInt8? {
        guard isError, params.count >= 2 else { return nil }
        return params[1]
    }

    /// True when `self` is the reply (or error reply) to `request`.
    public func answers(_ request: HIDPPMessage) -> Bool {
        if isError, let failed = failedRequest {
            return failed.featureIndex == request.featureIndex
                && failed.functionAndSoftwareID == request.functionAndSoftwareID
        }
        return featureIndex == request.featureIndex
            && function == request.function
            && softwareID == request.softwareID
    }
}

public enum HIDPPError: Error, Equatable, CustomStringConvertible {
    case timeout
    case device(code: UInt8)
    case featureNotSupported(UInt16)
    case badReply

    public var description: String {
        switch self {
        case .timeout: return "The device did not answer in time."
        case .device(let code): return "The device returned HID++ error \(code) (\(HIDPPError.name(of: code)))."
        case .featureNotSupported(let id): return String(format: "This device does not support HID++ feature 0x%04X.", id)
        case .badReply: return "The device sent a reply Kursor could not read."
        }
    }

    static func name(of code: UInt8) -> String {
        switch code {
        case 1: return "unknown"
        case 2: return "invalid argument"
        case 3: return "out of range"
        case 4: return "hardware error"
        case 5: return "Logitech internal"
        case 6: return "invalid feature index"
        case 7: return "invalid function"
        case 8: return "busy"
        case 9: return "unsupported"
        default: return "code \(code)"
        }
    }
}
