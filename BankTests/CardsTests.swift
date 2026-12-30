import XCTest
@testable import Bank

@MainActor
final class CardsTests: XCTestCase {
    private func card(_ digits: String, invoice: Decimal = 0, available: Decimal = 100) -> PaymentCard {
        PaymentCard(id: UUID(), institution: "Teste", type: .virtual, lastDigits: digits, holderName: "TESTE", invoiceAmount: invoice, availableLimit: available)
    }

    func testLimitFraction() {
        XCTAssertEqual(card("1", invoice: 250, available: 750).totalLimit, 1000)
        XCTAssertEqual(card("1", invoice: 250, available: 750).usedLimitFraction, 0.25, accuracy: 0.0001)
        XCTAssertEqual(card("1", invoice: 0, available: 0).usedLimitFraction, 0)
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = BankRepositoryStub()
        let viewModel = CardsViewModel(repository: repository)
        repository.cards = [card("1")]
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }

        repository.holdsFetches = false
        repository.cards = [card("2")]
        await viewModel.load()
        repository.releaseFetch()
        await older.value

        XCTAssertEqual(viewModel.cards.map(\.lastDigits), ["2"])
    }

    func testLoadingStaysOnUntilTheNewestResponse() async throws {
        let repository = BankRepositoryStub()
        let viewModel = CardsViewModel(repository: repository)
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }
        let newer = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 2 }

        repository.releaseFetch()
        await older.value
        XCTAssertTrue(viewModel.isLoading)

        repository.releaseFetch()
        await newer.value
        XCTAssertFalse(viewModel.isLoading)
    }
}
