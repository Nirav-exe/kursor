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

    // MARK: Following the front app

    private let kursor = "io.github.nirav-exe.Kursor"
    private let claude = "com.anthropic.claudefordesktop"

    /// Picking a profile by hand must survive a visit to Kursor's own dashboard.
    func testManualChoiceSurvivesKursorsOwnWindow() {
        let code = profile("Code", apps: [claude]), music = profile("Music", apps: ["com.apple.Music"])
        var switcher = AutoSwitcher(ownBundleID: kursor)
        XCTAssertEqual(switcher.appActivated(claude, enabled: true, in: [code, music], activeID: music.id)?.id, code.id)
        // The user picks Music by hand, opens the dashboard and goes back to the same app.
        XCTAssertNil(switcher.appActivated(kursor, enabled: true, in: [code, music], activeID: music.id))
        XCTAssertNil(switcher.appActivated(claude, enabled: true, in: [code, music], activeID: music.id))
    }

    func testAnotherAppStillSwitchesAfterKursorsOwnWindow() {
        let code = profile("Code", apps: [claude]), music = profile("Music", apps: ["com.apple.Music"])
        var switcher = AutoSwitcher(ownBundleID: kursor)
        _ = switcher.appActivated(claude, enabled: true, in: [code, music], activeID: code.id)
        _ = switcher.appActivated(kursor, enabled: true, in: [code, music], activeID: code.id)
        XCTAssertEqual(switcher.appActivated("com.apple.Music", enabled: true, in: [code, music], activeID: code.id)?.id,
                       music.id)
        // Leaving for an app no profile lists keeps the profile; coming back to a listed one switches.
        XCTAssertNil(switcher.appActivated("com.apple.Safari", enabled: true, in: [code, music], activeID: music.id))
        XCTAssertEqual(switcher.appActivated(claude, enabled: true, in: [code, music], activeID: music.id)?.id, code.id)
    }

    /// Turning auto-switch on acts at once on the app in front, even one that came there while it was off.
    func testTurningOnUsesTheAppInFront() {
        let code = profile("Code", apps: [claude]), music = profile("Music", apps: [])
        var switcher = AutoSwitcher(ownBundleID: kursor)
        XCTAssertNil(switcher.turnedOn(frontmost: kursor, in: [code, music], activeID: music.id))
        XCTAssertEqual(switcher.turnedOn(frontmost: claude, in: [code, music], activeID: music.id)?.id, code.id)
        XCTAssertNil(switcher.appActivated(claude, enabled: false, in: [code, music], activeID: music.id))
        _ = switcher.appActivated(kursor, enabled: false, in: [code, music], activeID: music.id)
        XCTAssertEqual(switcher.turnedOn(frontmost: kursor, in: [code, music], activeID: music.id)?.id, code.id)
    }
}
