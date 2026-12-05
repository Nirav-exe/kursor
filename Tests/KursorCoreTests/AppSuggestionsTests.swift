import XCTest
@testable import KursorCore

final class AppSuggestionsTests: XCTestCase {
    func testIconPicksTheCategory() {
        XCTAssertEqual(AppSuggestions.categories(name: "Anything", symbol: "music.note"), [.music])
    }

    func testNameAddsCategories() {
        XCTAssertEqual(AppSuggestions.categories(name: "Coding and music", symbol: "moon"), [.coding, .music])
    }

    func testCodingSuggestsXcodeFirstAndSkipsAdded() {
        let list = AppSuggestions.recommended(name: "Coding", symbol: "chevron.left.forwardslash.chevron.right",
                                              excluding: ["com.apple.dt.xcode"])
        XCTAssertFalse(list.contains("com.apple.dt.Xcode"))
        XCTAssertEqual(list.first, "com.microsoft.VSCode")
    }

    func testNoMatchSuggestsEverythingOnce() {
        let list = AppSuggestions.recommended(name: "Evening", symbol: "moon", excluding: [])
        XCTAssertEqual(list.count, Set(list).count)
        XCTAssertTrue(list.contains("com.spotify.client"))
    }
}
