import XCTest
@testable import Bank

final class PixTransferValidationTests: XCTestCase {
    func testValidCPFKey() {
        XCTAssertTrue(PixValidator.isValid(key: "12345678901"))
    }

    func testValidEmailKey() {
        XCTAssertTrue(PixValidator.isValid(key: "ana@email.com"))
    }

    func testValidRandomKey() {
        XCTAssertTrue(PixValidator.isValid(key: UUID().uuidString))
    }

    func testInvalidEmptyKey() {
        XCTAssertFalse(PixValidator.isValid(key: ""))
    }

    func testInvalidShortKey() {
        XCTAssertFalse(PixValidator.isValid(key: "abc"))
    }
}
