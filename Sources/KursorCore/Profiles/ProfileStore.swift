import Foundation

/// Saves profiles as human-readable JSON on this Mac only.
/// Default location: ~/Library/Application Support/Kursor/profiles.json
/// (Kursor Dev, the development build, uses its own "Kursor Dev" folder.)
public struct ProfileStore: Sendable {
    public struct Contents: Codable, Equatable, Sendable {
        public var version: Int = 1
        public var profiles: [Profile]
        public var activeProfileID: UUID?

        public init(profiles: [Profile], activeProfileID: UUID?) {
            self.profiles = profiles
            self.activeProfileID = activeProfileID
        }
    }

    public let fileURL: URL

    public init(directory: URL? = nil) {
        let base = directory ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.folderName(bundleIdentifier: Bundle.main.bundleIdentifier), isDirectory: true)
        self.fileURL = base.appendingPathComponent("profiles.json")
    }

    static func folderName(bundleIdentifier: String?) -> String {
        bundleIdentifier?.hasSuffix(".dev") == true ? "Kursor Dev" : "Kursor"
    }

    /// Where an unreadable profiles file is kept, so the next save can't overwrite it.
    public var backupURL: URL { fileURL.deletingLastPathComponent().appendingPathComponent("profiles.bad.json") }

    /// Loads saved profiles, or the built-in defaults on first launch.
    /// If the saved file can't be read, it is moved to `backupURL` and `UnreadableProfiles` is thrown.
    public func load() throws -> Contents {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return Contents(profiles: Profile.defaults, activeProfileID: Profile.defaults.first?.id)
        }
        do {
            let data = try Data(contentsOf: fileURL)
            return try JSONDecoder().decode(Contents.self, from: data)
        } catch {
            try? FileManager.default.removeItem(at: backupURL)
            let kept = (try? FileManager.default.moveItem(at: fileURL, to: backupURL)) != nil
            throw UnreadableProfiles(backupURL: kept ? backupURL : nil, underlying: error)
        }
    }

    public func save(_ contents: Contents) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(contents).write(to: fileURL, options: .atomic)
    }
}

/// The saved profiles file exists but couldn't be read.
public struct UnreadableProfiles: LocalizedError {
    /// Where the unreadable file was moved, or nil if it couldn't be moved.
    public let backupURL: URL?
    public let underlying: Error

    public var errorDescription: String? {
        guard let backupURL else { return "The file couldn't be read: \(underlying.localizedDescription)" }
        return "The old file is kept as \(backupURL.lastPathComponent) in Application Support › \(backupURL.deletingLastPathComponent().lastPathComponent)."
    }
}
