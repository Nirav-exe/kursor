@testable import KursorCore
import XCTest

final class WriteThrottleTests: XCTestCase {
    func testFirstWriteGoesStraightOut() {
        var throttle = WriteThrottle(minimumInterval: 1)
        XCTAssertEqual(throttle.reserve(now: Date(timeIntervalSince1970: 100)), 0)
    }

    func testWritesCloseTogetherAreSpacedOut() {
        var throttle = WriteThrottle(minimumInterval: 1)
        let t0 = Date(timeIntervalSince1970: 100)
        XCTAssertEqual(throttle.reserve(now: t0), 0)
        XCTAssertEqual(throttle.reserve(now: t0.addingTimeInterval(0.25)), 0.75, accuracy: 1e-9)
        // The next one queues behind the reserved slot at t0 + 1.
        XCTAssertEqual(throttle.reserve(now: t0.addingTimeInterval(0.5)), 1.5, accuracy: 1e-9)
    }

    func testWriteAfterAQuietGapIsImmediate() {
        var throttle = WriteThrottle(minimumInterval: 1)
        let t0 = Date(timeIntervalSince1970: 100)
        _ = throttle.reserve(now: t0)
        XCTAssertEqual(throttle.reserve(now: t0.addingTimeInterval(5)), 0)
    }
}
