@testable import KursorCore
import XCTest

final class UpdateCheckerTests: XCTestCase {
    private let releases = "https://github.com/Nirav-exe/kursor/releases"

    private func status(tag: String, url: String? = nil, installed: String) -> UpdateStatus {
        let url = url ?? "\(releases)/tag/\(tag)"
        let json = #"{"tag_name": "\#(tag)", "html_url": "\#(url)", "draft": false}"#
        return UpdateChecker.status(from: Data(json.utf8), installed: installed)
    }

    // MARK: Version comparison

    func testComponentsCompareAsNumbersNotText() {
        XCTAssertTrue(UpdateChecker.isVersion("v1.0.10", newerThan: "1.0.9"))
        XCTAssertFalse(UpdateChecker.isVersion("v1.0.9", newerThan: "1.0.10"))
    }

    func testSameVersionIsNotNewer() {
        XCTAssertFalse(UpdateChecker.isVersion("v1.0.2", newerThan: "1.0.2"))
        XCTAssertFalse(UpdateChecker.isVersion("v1.1", newerThan: "1.1.0"))
    }

    func testEarlierComponentsWin() {
        XCTAssertTrue(UpdateChecker.isVersion("v2.0.0", newerThan: "1.9.9"))
        XCTAssertFalse(UpdateChecker.isVersion("v1.9.9", newerThan: "2.0"))
    }

    func testPrereleasesAreIgnored() {
        XCTAssertFalse(UpdateChecker.isVersion("v1.1.0-beta.1", newerThan: "1.0.2"))
    }

    // MARK: Reading GitHub's answer

    func testNewerReleaseIsAvailableWithItsOwnPage() {
        XCTAssertEqual(status(tag: "v1.0.3", installed: "1.0.2"),
                       .updateAvailable(version: "1.0.3", url: URL(string: "\(releases)/tag/v1.0.3")!))
    }

    func testCurrentReleaseIsUpToDate() {
        XCTAssertEqual(status(tag: "v1.0.2", installed: "1.0.2"), .upToDate)
    }

    func testLinksOutsideTheReleasesPageAreReplaced() {
        for bad in ["https://evil.example/kursor", "http://github.com/Nirav-exe/kursor/releases/tag/v9",
                    "https://github.com/Nirav-exe/kursor/releases.evil.example/",
                    "https://github.com/Nirav-exe/kursor/releases/../../../evil/app"] {
            XCTAssertEqual(status(tag: "v9.0.0", url: bad, installed: "1.0.2"),
                           .updateAvailable(version: "9.0.0", url: URL(string: releases)!), bad)
        }
    }

    func testUnreadableAnswersFail() {
        for body in ["not json", #"{"message": "Not Found"}"#] {
            guard case .failed = UpdateChecker.status(from: Data(body.utf8), installed: "1.0.2") else {
                return XCTFail("expected a failure for \(body)")
            }
        }
        guard case .failed = status(tag: "nightly", installed: "1.0.2") else {
            return XCTFail("expected a failure for a tag that is not a version")
        }
    }

    // MARK: The request

    func testRequestSendsOnlyTheAppVersion() {
        let request = UpdateChecker.request(installed: "1.0.2")
        XCTAssertEqual(request.url?.absoluteString, "https://api.github.com/repos/Nirav-exe/kursor/releases/latest")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.timeoutInterval, 10)
        XCTAssertEqual(request.allHTTPHeaderFields,
                       ["Accept": "application/vnd.github+json", "User-Agent": "Kursor/1.0.2"])
    }
}
