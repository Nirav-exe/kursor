import Foundation

/// HID LampArray, the open USB standard behind Windows "Dynamic Lighting" (usage page 0x59,
/// "Lighting and Illumination", in the USB HID Usage Tables).
///
/// A LampArray device describes itself: how many lamps it has, where each one sits, and how
/// many colour levels each supports. Report IDs and sizes differ between devices, so they are
/// read from the device's report descriptor instead of being hard-coded.
/// All reports are feature reports, and nothing here is saved on the device.
public struct LampArrayProtocol: Sendable {
    public static let usagePage: UInt16 = 0x59

    public enum Usage {
        public static let lampArray: UInt16 = 0x01
        public static let lampCount: UInt16 = 0x03
        public static let boundingBoxWidth: UInt16 = 0x04
        public static let boundingBoxHeight: UInt16 = 0x05
        public static let boundingBoxDepth: UInt16 = 0x06
        public static let lampArrayKind: UInt16 = 0x07
        public static let minUpdateInterval: UInt16 = 0x08
        public static let lampID: UInt16 = 0x21
        public static let positionX: UInt16 = 0x23
        public static let positionY: UInt16 = 0x24
        public static let positionZ: UInt16 = 0x25
        public static let lampPurposes: UInt16 = 0x26
        public static let redLevelCount: UInt16 = 0x28
        public static let greenLevelCount: UInt16 = 0x29
        public static let blueLevelCount: UInt16 = 0x2A
        public static let intensityLevelCount: UInt16 = 0x2B
        public static let isProgrammable: UInt16 = 0x2C
        public static let redChannel: UInt16 = 0x51
        public static let greenChannel: UInt16 = 0x52
        public static let blueChannel: UInt16 = 0x53
        public static let intensityChannel: UInt16 = 0x54
        public static let lampUpdateFlags: UInt16 = 0x55
        public static let lampIDStart: UInt16 = 0x61
        public static let lampIDEnd: UInt16 = 0x62
        public static let autonomousMode: UInt16 = 0x71
    }

    /// What the device is, as it reports itself.
    public enum Kind: UInt32, Sendable {
        case undefined = 0, keyboard, mouse, gameController, peripheral, scene, notification,
             chassis, wearable, furniture, art, headset, microphone, speaker
    }

    public struct Attributes: Equatable, Sendable {
        public var lampCount: Int
        /// Size of the device's lit area, in micrometres.
        public var width: Int, height: Int, depth: Int
        public var kind: Kind
        /// The fastest the device accepts colour updates, in microseconds.
        public var minUpdateInterval: Int
    }

    /// How many steps each colour channel has. 255 means plain 8-bit colour.
    public struct Levels: Equatable, Sendable {
        public var red: Int, green: Int, blue: Int, intensity: Int
        public static let standard = Levels(red: 255, green: 255, blue: 255, intensity: 1)
    }

    public struct Lamp: Equatable, Sendable {
        public var id: Int
        /// Position inside the bounding box, in micrometres.
        public var x: Int, y: Int, z: Int
        public var purposes: UInt32
        public var levels: Levels
        public var isProgrammable: Bool
    }

    public enum ProtocolError: Error, CustomStringConvertible, Equatable {
        case missingReport(String)
        case unnumberedReports

        public var description: String {
            switch self {
            case .missingReport(let name): return "This Dynamic Lighting device has no \(name) report."
            case .unnumberedReports: return "This Dynamic Lighting device doesn't number its reports, which Kursor doesn't support yet."
            }
        }
    }

    public let descriptor: HIDReportDescriptor
    public let attributesReportID: UInt8
    public let lampRequestReportID: UInt8
    public let lampResponseReportID: UInt8
    public let multiUpdateReportID: UInt8
    public let rangeUpdateReportID: UInt8
    public let controlReportID: UInt8
    /// How many lamps one multi-update report can set.
    public let multiUpdateCapacity: Int

    public init(descriptor: HIDReportDescriptor) throws {
        self.descriptor = descriptor
        let features = descriptor.fields.filter { $0.type == .feature && $0.usagePage == Self.usagePage }
        var usagesByReport: [UInt8: Set<UInt16>] = [:]
        for field in features { usagesByReport[field.reportID, default: []].insert(field.usage) }

        // Each LampArray report is recognised by a usage only it carries, so this works
        // whether or not the descriptor wraps each report in its own collection.
        func report(with usage: UInt16, without excluded: Set<UInt16> = [], _ name: String) throws -> UInt8 {
            let match = usagesByReport.keys.sorted().first { id in
                let usages = usagesByReport[id]!
                return usages.contains(usage) && usages.isDisjoint(with: excluded)
            }
            guard let match else { throw ProtocolError.missingReport(name) }
            guard match != 0 else { throw ProtocolError.unnumberedReports }
            return match
        }
        attributesReportID = try report(with: Usage.boundingBoxWidth, "attributes")
        lampResponseReportID = try report(with: Usage.positionX, "lamp attributes")
        let multiID = try report(with: Usage.redChannel, without: [Usage.lampIDStart], "multi-lamp update")
        multiUpdateReportID = multiID
        rangeUpdateReportID = try report(with: Usage.lampIDStart, "lamp range update")
        controlReportID = try report(with: Usage.autonomousMode, "control")
        lampRequestReportID = try report(
            with: Usage.lampID, without: [Usage.positionX, Usage.redChannel, Usage.lampCount], "lamp request")
        multiUpdateCapacity = features.filter { $0.reportID == multiID && $0.usage == Usage.lampID }.count
    }

    // MARK: Reading

    public var attributesReportLength: Int { descriptor.reportLength(.feature, reportID: attributesReportID) }
    public var lampResponseReportLength: Int { descriptor.reportLength(.feature, reportID: lampResponseReportID) }

    public func parseAttributes(_ report: [UInt8]) -> Attributes {
        let read = reader(report, attributesReportID)
        return Attributes(
            lampCount: read(Usage.lampCount),
            width: read(Usage.boundingBoxWidth), height: read(Usage.boundingBoxHeight),
            depth: read(Usage.boundingBoxDepth),
            kind: Kind(rawValue: UInt32(read(Usage.lampArrayKind))) ?? .undefined,
            minUpdateInterval: read(Usage.minUpdateInterval))
    }

    /// Asks for one lamp's attributes; the answer comes back in the lamp response report.
    public func lampRequest(lampID: Int) -> [UInt8] {
        var report = blank(lampRequestReportID)
        set(&report, lampRequestReportID, Usage.lampID, lampID)
        return report
    }

    public func parseLamp(_ report: [UInt8]) -> Lamp {
        let read = reader(report, lampResponseReportID)
        func levels(_ usage: UInt16, _ fallback: Int) -> Int {
            let value = read(usage)
            return value > 0 ? value : fallback
        }
        return Lamp(
            id: read(Usage.lampID), x: read(Usage.positionX), y: read(Usage.positionY), z: read(Usage.positionZ),
            purposes: UInt32(read(Usage.lampPurposes)),
            levels: Levels(red: levels(Usage.redLevelCount, 255), green: levels(Usage.greenLevelCount, 255),
                           blue: levels(Usage.blueLevelCount, 255), intensity: levels(Usage.intensityLevelCount, 1)),
            isProgrammable: read(Usage.isProgrammable) != 0)
    }

    // MARK: Writing

    /// `autonomous: false` lets Kursor drive the lamps; `true` hands them back to the device.
    public func control(autonomous: Bool) -> [UInt8] {
        var report = blank(controlReportID)
        set(&report, controlReportID, Usage.autonomousMode, autonomous ? 1 : 0)
        return report
    }

    /// Sets every lamp from `first` to `last` to one colour.
    public func rangeUpdate(first: Int, last: Int, color: RGBColor, brightness: Double = 1,
                            levels: Levels = .standard) -> [UInt8] {
        var report = blank(rangeUpdateReportID)
        let id = rangeUpdateReportID
        set(&report, id, Usage.lampUpdateFlags, 1)        // bit 0: update complete, show it now
        set(&report, id, Usage.lampIDStart, first)
        set(&report, id, Usage.lampIDEnd, last)
        let channels = Self.channels(color, brightness: brightness, levels: levels)
        set(&report, id, Usage.redChannel, channels.red)
        set(&report, id, Usage.greenChannel, channels.green)
        set(&report, id, Usage.blueChannel, channels.blue)
        set(&report, id, Usage.intensityChannel, channels.intensity)
        return report
    }

    /// Sets lamps to individual colours, split into as many reports as needed.
    /// Only the last report says "update complete", so the device shows them all at once.
    public func multiUpdate(_ colors: [(lampID: Int, color: RGBColor)], brightness: Double = 1,
                            levels: Levels = .standard) -> [[UInt8]] {
        guard multiUpdateCapacity > 0, !colors.isEmpty else { return [] }
        let id = multiUpdateReportID
        let slots = (
            ids: descriptor.fields.filter { $0.reportID == id && $0.type == .feature && $0.usage == Usage.lampID },
            red: descriptor.fields.filter { $0.reportID == id && $0.type == .feature && $0.usage == Usage.redChannel },
            green: descriptor.fields.filter { $0.reportID == id && $0.type == .feature && $0.usage == Usage.greenChannel },
            blue: descriptor.fields.filter { $0.reportID == id && $0.type == .feature && $0.usage == Usage.blueChannel },
            intensity: descriptor.fields.filter { $0.reportID == id && $0.type == .feature && $0.usage == Usage.intensityChannel })
        let chunks = stride(from: 0, to: colors.count, by: multiUpdateCapacity).map {
            Array(colors[$0..<min($0 + multiUpdateCapacity, colors.count)])
        }
        return chunks.enumerated().map { index, chunk in
            var report = blank(id)
            set(&report, id, Usage.lampCount, chunk.count)
            set(&report, id, Usage.lampUpdateFlags, index == chunks.count - 1 ? 1 : 0)
            for (slot, entry) in chunk.enumerated() {
                let channels = Self.channels(entry.color, brightness: brightness, levels: levels)
                write(&report, slots.ids, slot, entry.lampID)
                write(&report, slots.red, slot, channels.red)
                write(&report, slots.green, slot, channels.green)
                write(&report, slots.blue, slot, channels.blue)
                write(&report, slots.intensity, slot, channels.intensity)
            }
            return report
        }
    }

    // MARK: Layout

    /// Which of `columns` vertical strips each lamp falls in, left to right, by its X position.
    /// Used to spread the music visualiser across a device of any shape.
    public static func columns(for lamps: [Lamp], count columns: Int) -> [Int: Int] {
        guard columns > 0, let minX = lamps.map(\.x).min(), let maxX = lamps.map(\.x).max() else { return [:] }
        let span = max(maxX - minX, 1)
        var result: [Int: Int] = [:]
        for lamp in lamps {
            let position = Double(lamp.x - minX) / Double(span)
            result[lamp.id] = min(Int(position * Double(columns)), columns - 1)
        }
        return result
    }

    /// Places each lamp on a grid of `columns` × `rows` by its X and Y position (row 0 at the
    /// top), so keyboard visualiser frames can be shown on a device of any shape.
    public static func grid(for lamps: [Lamp], columns: Int, rows: Int) -> [Int: (column: Int, row: Int)] {
        let columnOf = Self.columns(for: lamps, count: columns)
        guard rows > 0, let minY = lamps.map(\.y).min(), let maxY = lamps.map(\.y).max() else { return [:] }
        let span = max(maxY - minY, 1)
        var result: [Int: (column: Int, row: Int)] = [:]
        for lamp in lamps {
            let row = min(Int(Double(lamp.y - minY) / Double(span) * Double(rows)), rows - 1)
            result[lamp.id] = (columnOf[lamp.id] ?? 0, row)
        }
        return result
    }

    /// Scales an 8-bit colour, dimmed by `brightness`, to the lamp's own number of levels.
    /// Brightness is applied to the colour, and intensity is left at full unless the lamp is off.
    public static func channels(_ color: RGBColor, brightness: Double, levels: Levels)
        -> (red: Int, green: Int, blue: Int, intensity: Int) {
        let dim = min(max(brightness, 0), 1)
        func scale(_ value: UInt8, _ steps: Int) -> Int {
            min(max(Int((Double(value) * dim / 255 * Double(steps)).rounded()), 0), steps)
        }
        let red = scale(color.red, levels.red), green = scale(color.green, levels.green)
        let blue = scale(color.blue, levels.blue)
        let isOff = red == 0 && green == 0 && blue == 0
        return (red, green, blue, isOff ? 0 : levels.intensity)
    }

    // MARK: Helpers

    private func blank(_ reportID: UInt8) -> [UInt8] {
        var report = [UInt8](repeating: 0, count: descriptor.reportLength(.feature, reportID: reportID))
        report[0] = reportID
        return report
    }

    private func reader(_ report: [UInt8], _ reportID: UInt8) -> (UInt16) -> Int {
        let fields = descriptor.fields.filter { $0.type == .feature && $0.reportID == reportID && $0.usagePage == Self.usagePage }
        return { usage in
            guard let field = fields.first(where: { $0.usage == usage }) else { return 0 }
            return Int(HIDReportBits.read(report, field))
        }
    }

    private func set(_ report: inout [UInt8], _ reportID: UInt8, _ usage: UInt16, _ value: Int) {
        guard let field = descriptor.fields.first(where: {
            $0.type == .feature && $0.reportID == reportID && $0.usagePage == Self.usagePage && $0.usage == usage
        }) else { return }
        HIDReportBits.write(UInt32(clamping: value), into: &report, field)
    }

    private func write(_ report: inout [UInt8], _ fields: [HIDReportDescriptor.Field], _ slot: Int, _ value: Int) {
        guard fields.indices.contains(slot) else { return }
        HIDReportBits.write(UInt32(clamping: value), into: &report, fields[slot])
    }
}
