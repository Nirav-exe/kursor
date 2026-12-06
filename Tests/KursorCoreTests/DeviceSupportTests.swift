import XCTest
@testable import KursorCore

final class DeviceSupportTests: XCTestCase {
    func testOnlyTheTwoTriedModelsAreConfirmed() {
        XCTAssertTrue(KnownDevices.isConfirmed(vendorID: 0x046D, productID: 0xC08B))   // G502 HERO
        XCTAssertTrue(KnownDevices.isConfirmed(vendorID: 0x320F, productID: 0x5055))   // EvoFox Ronin
        XCTAssertFalse(KnownDevices.isConfirmed(vendorID: 0x046D, productID: 0xC098))  // G502 X
        XCTAssertFalse(KnownDevices.isConfirmed(vendorID: 0x320F, productID: 0x5000))
    }

    func testReceiverSlots() {
        XCTAssertEqual(KnownDevices.receiverSlots(productID: 0xC539, product: "USB Receiver"), 1)  // LIGHTSPEED
        XCTAssertEqual(KnownDevices.receiverSlots(productID: 0xC52B, product: "USB Receiver"), 6)  // Unifying
        XCTAssertEqual(KnownDevices.receiverSlots(productID: 0xC548, product: "USB Receiver"), 6)  // Bolt
        XCTAssertEqual(KnownDevices.receiverSlots(productID: 0xC5FF, product: "USB Receiver"), 6)  // unknown receiver
        XCTAssertNil(KnownDevices.receiverSlots(productID: 0xC08B, product: "G502 HERO Gaming Mouse"))
    }
}
