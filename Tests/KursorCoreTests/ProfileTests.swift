import XCTest
@testable import KursorCore

final class ProfileTests: XCTestCase {
    func testHexColor() {
        XCTAssertEqual(RGBColor(hex: "#00C8FF"), .cyan)
        XCTAssertEqual(RGBColor.cyan.hex, "#00C8FF")
        XCTAssertNil(RGBColor(hex: "nope"))
    }

    func testProfileRoundTripsThroughJSON() throws {
        let original = Profile.defaults
        let data = try JSONEncoder().encode(original)
        XCTAssertEqual(try JSONDecoder().decode([Profile].self, from: data), original)
    }

    func testStoreReturnsDefaultsThenSavedData() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ProfileStore(directory: dir)

        let first = try store.load()
        XCTAssertEqual(first.profiles.map(\.name), ["Coding", "Gaming", "Music"])

        var profiles = first.profiles
        profiles[0].mouse.dpiLevels = [1000]
        try store.save(.init(profiles: profiles, activeProfileID: profiles[1].id))

        let reloaded = try store.load()
        XCTAssertEqual(reloaded.profiles[0].mouse.dpiLevels, [1000])
        XCTAssertEqual(reloaded.activeProfileID, profiles[1].id)
    }

    func testUnreadableFileIsKeptAsBackup() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ProfileStore(directory: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let garbage = Data("not json".utf8)
        try garbage.write(to: store.fileURL)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual((error as? UnreadableProfiles)?.backupURL, store.backupURL)
        }
        XCTAssertEqual(try Data(contentsOf: store.backupURL), garbage)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.fileURL.path))
        // With the bad file moved aside, the next load starts from the defaults.
        XCTAssertEqual(try store.load().profiles.map(\.name), ["Coding", "Gaming", "Music"])
    }

    /// The development app must never read or change the everyday app's profiles.
    func testDevelopmentAppKeepsItsOwnFolder() {
        XCTAssertEqual(ProfileStore.folderName(bundleIdentifier: "io.github.nirav-exe.Kursor"), "Kursor")
        XCTAssertEqual(ProfileStore.folderName(bundleIdentifier: "io.github.nirav-exe.Kursor.dev"), "Kursor Dev")
        XCTAssertEqual(ProfileStore.folderName(bundleIdentifier: nil), "Kursor")
    }
}
