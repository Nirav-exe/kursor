import Foundation

/// Saves profiles as human-readable JSON on this Mac only.
/// Default location: ~/Library/Application Support/Kursor/profiles.json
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
            .appendingPathComponent("Kursor", isDirectory: true)
        self.fileURL = base.appendingPathComponent("profiles.json")
    }

    /// Loads saved profiles, or the built-in defaults on first launch.
    public func load() throws -> Contents {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return Contents(profiles: Profile.defaults, activeProfileID: Profile.defaults.first?.id)
        }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder().decode(Contents.self, from: data)
    }

    public func save(_ contents: Contents) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(contents).write(to: fileURL, options: .atomic)
    }
}
