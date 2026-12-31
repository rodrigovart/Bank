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

    func testAKnownBankUsesItsBrandAndTheOthersOnlyTheInitials() {
        guard case .brand(.itau, "IU") = BankBadge.bank("Itaú Unibanco") else { return XCTFail("Itaú") }
        guard case .brand(.mercadoPago, "MP") = BankBadge.bank("Mercado Pago") else { return XCTFail("Mercado Pago") }
        guard case .monogram("BH", _) = BankBadge.bank("Banco Horizonte") else { return XCTFail("Desconhecido") }
    }
}
