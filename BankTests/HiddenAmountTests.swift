import BankComponents
import BankCore
import XCTest
@testable import Bank

final class HiddenAmountTests: XCTestCase {
    func testHiddenTextRevealsNothingAboutTheAmount() {
        XCTAssertEqual(
            HiddenAmount.text(for: 1234.56, isHidden: true),
            HiddenAmount.text(for: 7, isHidden: true),
            "O tamanho do texto não pode indicar o tamanho do valor"
        )
        XCTAssertFalse(HiddenAmount.text(for: 1234.56, isHidden: true).contains(where: \.isNumber))
        XCTAssertEqual(HiddenAmount.text(for: 1234.56, isHidden: false), CurrencyFormatter.string(from: 1234.56))
    }
}
