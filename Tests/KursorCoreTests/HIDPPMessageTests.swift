import XCTest
@testable import KursorCore

final class HIDPPMessageTests: XCTestCase {
    func testEncodesLongReport() {
        let message = HIDPPMessage(deviceIndex: 0xFF, featureIndex: 0x00, function: 0x1,
                                   softwareID: 0x0A, params: [0, 0, 0x5A])
        let bytes = message.encoded()
        XCTAssertEqual(bytes.count, 20)
        XCTAssertEqual(Array(bytes.prefix(7)), [0x11, 0xFF, 0x00, 0x1A, 0x00, 0x00, 0x5A])
        XCTAssertTrue(bytes.dropFirst(7).allSatisfy { $0 == 0 })
    }

    func testTruncatesOverlongParams() {
        let message = HIDPPMessage(deviceIndex: 0xFF, featureIndex: 1, function: 0, softwareID: 1,
                                   params: Array(repeating: 7, count: 40))
        XCTAssertEqual(message.encoded().count, 20)
    }

    func testDecodesReplyAndMatchesRequest() {
        let request = HIDPPMessage(deviceIndex: 0xFF, featureIndex: 0x05, function: 0x2, softwareID: 0x0A)
        let reply = HIDPPMessage.decode([0x11, 0xFF, 0x05, 0x2A, 0x00, 0x06, 0x40, 0x03, 0x20] + Array(repeating: 0, count: 11))
        XCTAssertNotNil(reply)
        XCTAssertTrue(reply!.answers(request))
        XCTAssertFalse(reply!.isError)
        XCTAssertEqual(Array(reply!.params.prefix(5)), [0x00, 0x06, 0x40, 0x03, 0x20])
    }

    func testIgnoresReplyForOtherFunction() {
        let request = HIDPPMessage(deviceIndex: 0xFF, featureIndex: 0x05, function: 0x2, softwareID: 0x0A)
        let other = HIDPPMessage.decode([0x11, 0xFF, 0x05, 0x3A] + Array(repeating: 0, count: 16))!
        XCTAssertFalse(other.answers(request))
    }

    func testDecodesHIDPP20Error() {
        let request = HIDPPMessage(deviceIndex: 0xFF, featureIndex: 0x05, function: 0x3, softwareID: 0x0A)
        // [0x11, dev, 0xFF, failedFeatureIndex, failedFunctionAndSW, errorCode]
        let error = HIDPPMessage.decode([0x11, 0xFF, 0xFF, 0x05, 0x3A, 0x02] + Array(repeating: 0, count: 14))!
        XCTAssertTrue(error.isError)
        XCTAssertEqual(error.errorCode, 2)
        XCTAssertTrue(error.answers(request))
    }

    func testRejectsNonHIDPPReports() {
        XCTAssertNil(HIDPPMessage.decode([0x01, 0x00, 0x00, 0x00]))
        XCTAssertNil(HIDPPMessage.decode([0x11, 0xFF]))
    }
}
