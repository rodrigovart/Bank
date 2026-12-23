import XCTest
@testable import VartBank

final class CurrencyFormatterTests: XCTestCase {
    func testFormatsBRLWithTwoDecimals() {
        let formatted = CurrencyFormatter.string(from: 1234.56)
        XCTAssertTrue(formatted.hasPrefix("R$"))
        XCTAssertTrue(formatted.contains("1.234,56"))
    }

    func testFormatsZero() {
        let formatted = CurrencyFormatter.string(from: 0)
        XCTAssertTrue(formatted.hasPrefix("R$"))
        XCTAssertTrue(formatted.contains("0,00"))
    }
}
