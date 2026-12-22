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

    // MARK: Going back

    /// Runs app changes and picks the way AppModel does, keeping the active profile.
    private struct Session {
        var switcher = AutoSwitcher(ownBundleID: "io.github.nirav-exe.Kursor")
        let profiles: [Profile]
        var active: UUID?
        var enabled = true
        var name: String? { profiles.first { $0.id == active }?.name }

        mutating func open(_ app: String?, regular: Bool = true) -> String? {
            if let p = switcher.appActivated(app, isRegularApp: regular, enabled: enabled, in: profiles, activeID: active) {
                active = p.id
            }
            return name
        }
        mutating func pick(_ profile: String) {
            active = profiles.first { $0.name == profile }?.id
            switcher.pickedByHand()
        }
    }

    private func session(active: String) -> Session {
        let profiles = [profile("Code", apps: [claude]), profile("Game", apps: []), profile("Music", apps: ["com.apple.Music"])]
        return Session(profiles: profiles, active: profiles.first { $0.name == active }?.id)
    }

    func testLeavingForAnUnlistedAppGoesBack() {
        var s = session(active: "Game")
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        XCTAssertEqual(s.open("com.apple.Safari"), "Game")
        XCTAssertEqual(s.open("com.apple.finder"), "Game")
    }

    /// Goes back one step: to the profile active just before the last automatic switch.
    func testGoesBackToTheProfileBeforeTheLastSwitch() {
        var s = session(active: "Game")
        XCTAssertEqual(s.open(claude), "Code")
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        XCTAssertEqual(s.open("com.apple.Safari"), "Code")
        XCTAssertEqual(s.open("com.apple.finder"), "Code")
    }

    func testPickingByHandCancelsGoingBack() {
        var s = session(active: "Code")
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        s.pick("Game")
        XCTAssertEqual(s.open("com.apple.Safari"), "Game")
        // Picking the profile that is already on counts too.
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        s.pick("Music")
        XCTAssertEqual(s.open("com.apple.Safari"), "Music")
        // The pick is what the next switch goes back to.
        XCTAssertEqual(s.open(claude), "Code")
        XCTAssertEqual(s.open("com.apple.Safari"), "Music")
    }

    func testKursorAndSystemWindowsAreNotLeaving() {
        var s = session(active: "Game")
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        XCTAssertEqual(s.open(kursor), "Music")
        XCTAssertEqual(s.open("com.apple.loginwindow", regular: false), "Music")
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        XCTAssertEqual(s.open("com.apple.Safari"), "Game")
    }

    func testNoGoingBackWhileOffOrToADeletedProfile() {
        var s = session(active: "Game")
        XCTAssertEqual(s.open("com.apple.Music"), "Music")
        s.enabled = false
        XCTAssertEqual(s.open("com.apple.Safari"), "Music")
        s.enabled = true
        XCTAssertEqual(s.open("com.apple.finder"), "Music")

        let music = profile("Music", apps: ["com.apple.Music"])
        var switcher = AutoSwitcher(ownBundleID: kursor)
        _ = switcher.appActivated("com.apple.Music", enabled: true, in: [music], activeID: UUID())
        XCTAssertNil(switcher.appActivated("com.apple.Safari", enabled: true, in: [music], activeID: music.id))
    }

    func testGoesBackAfterTurningOn() {
        var s = session(active: "Game")
        s.enabled = false
        XCTAssertEqual(s.open("com.apple.Music"), "Game")
        s.enabled = true
        s.active = s.switcher.turnedOn(frontmost: nil, in: s.profiles, activeID: s.active)?.id
        XCTAssertEqual(s.name, "Music")
        XCTAssertEqual(s.open("com.apple.Safari"), "Game")
    }
}
