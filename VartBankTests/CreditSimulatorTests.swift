import XCTest
@testable import VartBank

final class CreditSimulatorTests: XCTestCase {
    func testMonthlyPaymentIsGreaterThanPrincipalDividedByInstallments() {
        let payment = CreditSimulator.monthlyPayment(amount: 5000, installments: 12, monthlyRate: 0.015)
        XCTAssertGreaterThan(payment, 5000 / 12)
    }

    func testZeroRateDividesEvenly() {
        let payment = CreditSimulator.monthlyPayment(amount: 1200, installments: 12, monthlyRate: 0)
        XCTAssertEqual(payment, 100)
    }

    func testTotalAmountExceedsPrincipal() {
        let offer = CreditOffer(amount: 5000, installments: 12, monthlyRate: 0.015)
        XCTAssertGreaterThan(offer.totalAmount, 5000)
    }
}
