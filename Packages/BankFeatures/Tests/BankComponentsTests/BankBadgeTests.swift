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

    func testTheLogoComesFirstAndTheInitialsAreTheFallback() {
        guard case .brand(.itau) = BankBadge.bank("Itaú Unibanco") else { return XCTFail("O pacote tem o logo") }
        guard case .monogram("BH", _) = BankBadge.bank("Banco Horizonte") else { return XCTFail("Não há logo") }
    }
}
