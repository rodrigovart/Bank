import XCTest
@testable import Bank

@MainActor
final class CardsTests: XCTestCase {
    private func card(_ digits: String, invoice: Decimal = 0, available: Decimal = 100) -> BankCard {
        BankCard(id: UUID(), type: .virtual, lastDigits: digits, holderName: "TESTE", invoiceAmount: invoice, availableLimit: available, isBlocked: false)
    }

    func testLimitFraction() {
        XCTAssertEqual(card("1", invoice: 250, available: 750).totalLimit, 1000)
        XCTAssertEqual(card("1", invoice: 250, available: 750).usedLimitFraction, 0.25, accuracy: 0.0001)
        XCTAssertEqual(card("1", invoice: 0, available: 0).usedLimitFraction, 0)
    }

    func testBlockingChangesOnlyTheSelectedCard() async {
        let repository = BankRepositoryStub()
        repository.cards = [card("1"), card("2")]
        let viewModel = CardsViewModel(repository: repository)
        await viewModel.load()
        viewModel.selectedID = repository.cards[1].id

        await viewModel.setBlocked(true)

        XCTAssertEqual(viewModel.cards.map(\.isBlocked), [false, true])
        XCTAssertEqual(viewModel.selectedCard?.isBlocked, true)
    }

    func testFailureKeepsTheCardAsItWas() async {
        let repository = BankRepositoryStub()
        repository.cards = [card("1")]
        let viewModel = CardsViewModel(repository: repository)
        await viewModel.load()
        repository.error = BankError.unavailable

        await viewModel.setBlocked(true)

        XCTAssertEqual(viewModel.selectedCard?.isBlocked, false)
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
    }

    func testBlockIsSaved() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let first = try await repository.fetchCards()[0]
        _ = try await repository.setCard(id: first.id, isBlocked: true)
        let cards = try await repository.fetchCards()
        XCTAssertEqual(cards.map(\.isBlocked), [true, false])
    }
}
