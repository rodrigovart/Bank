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

    func testTextRoundTripsAndIsEmptyForZero() {
        XCTAssertEqual(CurrencyInput.text(for: 0), "")
        let text = CurrencyInput.text(for: 1234.56)
        XCTAssertEqual(CurrencyInput.amount(from: text), Decimal(string: "1234.56"))
    }
}
