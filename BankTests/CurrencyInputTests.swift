import XCTest
@testable import Bank

final class CurrencyInputTests: XCTestCase {
    func testDigitsAreReadAsCents() {
        XCTAssertEqual(CurrencyInput.amount(from: "123456"), Decimal(string: "1234.56"))
    }

    func testThousandsSeparatorDoesNotChangeTheAmount() {
        XCTAssertEqual(CurrencyInput.amount(from: "1.234,56"), Decimal(string: "1234.56"))
        XCTAssertEqual(CurrencyInput.amount(from: "R$ 1.234,56"), Decimal(string: "1234.56"))
    }

    func testEmptyOrNonNumericTextIsZero() {
        XCTAssertEqual(CurrencyInput.amount(from: ""), 0)
        XCTAssertEqual(CurrencyInput.amount(from: "abc"), 0)
    }

    func testIgnoresDigitsBeyondTheMaximum() {
        XCTAssertEqual(CurrencyInput.amount(from: "9999999999999"), Decimal(string: "999999999.99"))
    }

    func testTypingAndDeletingMoveCents() {
        var text = ""
        for digit in ["1", "2", "3", "4", "5", "6"] {
            text = CurrencyInput.text(for: CurrencyInput.amount(editing: text, with: digit, replacesAll: false))
        }
        XCTAssertEqual(CurrencyInput.amount(from: text), Decimal(string: "1234.56"))
        XCTAssertEqual(CurrencyInput.amount(editing: text, with: "", replacesAll: false), Decimal(string: "123.45"))
    }

    func testReplacingAllDiscardsThePreviousAmount() {
        XCTAssertEqual(CurrencyInput.amount(editing: "R$ 9,99", with: "1.234,56", replacesAll: true), Decimal(string: "1234.56"))
        XCTAssertEqual(CurrencyInput.amount(editing: "R$ 9,99", with: "", replacesAll: true), 0)
    }

    func testTextRoundTripsAndIsEmptyForZero() {
        XCTAssertEqual(CurrencyInput.text(for: 0), "")
        let text = CurrencyInput.text(for: 1234.56)
        XCTAssertEqual(CurrencyInput.amount(from: text), Decimal(string: "1234.56"))
    }
}
