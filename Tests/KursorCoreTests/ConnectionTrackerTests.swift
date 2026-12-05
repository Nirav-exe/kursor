import IOKit
@testable import KursorCore
import XCTest

final class ConnectionTrackerTests: XCTestCase {
    func testReportsDevicesOnlyWhenTheyAppear() {
        var tracker = ConnectionTracker()
        XCTAssertEqual(tracker.update([]), [])
        XCTAssertEqual(tracker.update([.mouse]), [.mouse])
        XCTAssertEqual(tracker.update([.mouse]), [])
        XCTAssertEqual(tracker.update([.mouse, .keyboard]), [.keyboard])
        XCTAssertEqual(tracker.update([.keyboard]), [])
        XCTAssertEqual(tracker.update([.mouse, .keyboard]), [.mouse])
        XCTAssertEqual(tracker.connected, [.mouse, .keyboard])
    }

    func testTransientOpenFailureIsOnlyNotPermitted() {
        XCTAssertTrue(HIDError.openFailed(IOReturn(bitPattern: 0xE000_02E2)).isTransientOpenFailure)
        XCTAssertFalse(HIDError.openFailed(IOReturn(bitPattern: 0xE000_02C0)).isTransientOpenFailure)
        XCTAssertFalse(HIDError.sendFailed(IOReturn(bitPattern: 0xE000_02E2)).isTransientOpenFailure)
        XCTAssertFalse(HIDError.emptyReport.isTransientOpenFailure)
    }
}
