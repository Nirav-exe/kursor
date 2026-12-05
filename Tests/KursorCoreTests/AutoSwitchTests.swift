@testable import KursorCore
import XCTest

final class AutoSwitchTests: XCTestCase {
    private func profile(_ name: String, apps: [String]) -> Profile {
        var p = Profile(name: name)
        p.autoActivateBundleIDs = apps
        return p
    }

    func testMatchesListedAppIgnoringCase() {
        let coding = profile("Coding", apps: ["com.apple.dt.Xcode", "com.microsoft.VSCode"])
        let gaming = profile("Gaming", apps: ["com.valvesoftware.steam"])
        XCTAssertEqual(AutoSwitch.profile(forApp: "com.microsoft.vscode", in: [coding, gaming], activeID: gaming.id)?.id,
                       coding.id)
        XCTAssertEqual(AutoSwitch.profile(forApp: "com.valvesoftware.steam", in: [coding, gaming], activeID: nil)?.id,
                       gaming.id)
    }

    func testNoMatchOrAlreadyActiveGivesNil() {
        let coding = profile("Coding", apps: ["com.apple.dt.Xcode"])
        XCTAssertNil(AutoSwitch.profile(forApp: "com.apple.Safari", in: [coding], activeID: nil))
        XCTAssertNil(AutoSwitch.profile(forApp: "com.apple.dt.Xcode", in: [coding], activeID: coding.id))
        XCTAssertNil(AutoSwitch.profile(forApp: nil, in: [coding], activeID: nil))
        XCTAssertNil(AutoSwitch.profile(forApp: "", in: [profile("Empty", apps: [""])], activeID: nil))
    }

    func testFirstListedProfileWins() {
        let a = profile("A", apps: ["com.example.app"])
        let b = profile("B", apps: ["com.example.app"])
        XCTAssertEqual(AutoSwitch.profile(forApp: "com.example.app", in: [a, b], activeID: nil)?.id, a.id)
    }
}
