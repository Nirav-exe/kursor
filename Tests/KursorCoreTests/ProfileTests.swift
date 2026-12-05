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
}
