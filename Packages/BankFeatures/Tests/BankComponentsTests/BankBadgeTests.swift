import BankCore
import BankDesignSystem
import XCTest
@testable import BankComponents

final class BankBadgeTests: XCTestCase {
    func testMonograms() {
        XCTAssertEqual(BankBadge.monogram(of: "Banco Horizonte"), "BH")
        XCTAssertEqual(BankBadge.monogram(of: "Itaú"), "It")
        XCTAssertEqual(BankBadge.monogram(of: ""), "")
    }
}
