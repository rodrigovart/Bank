import XCTest
@testable import VartBank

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

    func testSendPixFailsWithInsufficientFunds() async throws {
        let repository = MockBankRepository()
        let account = try await repository.fetchAccount()
        do {
            _ = try await repository.sendPix(key: "ana@email.com", amount: account.balance + 1)
            XCTFail("Deveria falhar por saldo insuficiente")
        } catch let error as BankError {
            XCTAssertEqual(error, .insufficientFunds)
        }
    }
}
