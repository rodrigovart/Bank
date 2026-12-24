import XCTest
@testable import Bank

final class PixKeyTests: XCTestCase {
    func testAcceptsCPFWithAndWithoutMask() {
        XCTAssertEqual(PixKey("12345678909"), .cpf("12345678909"))
        XCTAssertEqual(PixKey("123.456.789-09"), .cpf("12345678909"))
    }

    func testRejectsCPFWithWrongCheckDigits() {
        XCTAssertNil(PixKey("12345678901"))
        XCTAssertNil(PixKey("123.456.789-00"))
    }

    func testRejectsCPFWithRepeatedDigits() {
        XCTAssertNil(PixKey("11111111111"))
        XCTAssertNil(PixKey("00000000000"))
    }

    func testAcceptsMobileWithAndWithoutCountryCode() {
        XCTAssertEqual(PixKey("(11) 98765-4321"), .phone("11987654321"))
        XCTAssertEqual(PixKey("+55 11 98765-4321"), .phone("11987654321"))
    }

    func testRejectsLandlineAndInvalidAreaCode() {
        XCTAssertNil(PixKey("1133334444"))
        XCTAssertNil(PixKey("+55 01 98765-4321"))
    }

    func testEmailIsNormalizedAndValidated() {
        XCTAssertEqual(PixKey(" Ana@Email.com "), .email("ana@email.com"))
        for invalid in ["ana@", "@email.com", "ana@email", "ana@email.", "ana maria@email.com", "a@b@c.com"] {
            XCTAssertNil(PixKey(invalid), invalid)
        }
    }

    func testAcceptsRandomKey() {
        let uuid = UUID()
        XCTAssertEqual(PixKey(uuid.uuidString), .random(uuid))
    }

    func testRejectsEmptyAndFreeText() {
        XCTAssertNil(PixKey(""))
        XCTAssertNil(PixKey("   "))
        XCTAssertNil(PixKey("abc"))
        XCTAssertNil(PixKey("cpf 12345678909"))
    }

    func testCPFIsPartiallyHiddenOnScreen() {
        XCTAssertEqual(PixKey("12345678909")?.displayText, "***.456.789-**")
    }
}
