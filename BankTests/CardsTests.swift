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

    func testBlockingChangesTheGivenCardEvenIfTheSelectionMoved() async {
        let repository = BankRepositoryStub()
        repository.cards = [card("1"), card("2")]
        let viewModel = CardsViewModel(repository: repository)
        await viewModel.load()
        let tappedID = repository.cards[1].id
        viewModel.selectedID = repository.cards[0].id

        let blocking = await viewModel.setBlocked(true, cardID: tappedID)
        XCTAssertEqual(blocking, .blocked)
        XCTAssertEqual(viewModel.cards.map(\.isBlocked), [false, true])

        let unblocking = await viewModel.setBlocked(false, cardID: tappedID)
        XCTAssertEqual(unblocking, .unblocked)
        XCTAssertEqual(viewModel.cards.map(\.isBlocked), [false, false])
    }

    func testRepeatedActionUpdatesTheCardOnlyOnce() async {
        let repository = BankRepositoryStub()
        repository.cards = [card("1")]
        repository.setCardDelay = .milliseconds(50)
        let viewModel = CardsViewModel(repository: repository)
        await viewModel.load()
        let id = repository.cards[0].id

        async let first = viewModel.setBlocked(true, cardID: id)
        async let second = viewModel.setBlocked(true, cardID: id)
        let results = await [first, second]

        XCTAssertEqual(results.compactMap { $0 }, [.blocked], "Um toque duplo mostra um aviso só")
        XCTAssertEqual(repository.setCardCount, 1)
        XCTAssertEqual(viewModel.cards.map(\.isBlocked), [true])
        XCTAssertFalse(viewModel.isUpdating)
    }

    func testCancellingTheUpdateShowsNoError() async throws {
        let repository = BankRepositoryStub()
        repository.cards = [card("1")]
        repository.setCardDelay = .seconds(5)
        let viewModel = CardsViewModel(repository: repository)
        await viewModel.load()
        let id = repository.cards[0].id

        let update = Task { await viewModel.setBlocked(true, cardID: id) }
        try await waitUntil { viewModel.isUpdating }
        update.cancel()
        let result = await update.value

        XCTAssertNil(result)
        XCTAssertEqual(viewModel.cards.map(\.isBlocked), [false])
        XCTAssertFalse(viewModel.isUpdating)
    }

    func testFailureKeepsTheCardAsItWas() async {
        let repository = BankRepositoryStub()
        repository.cards = [card("1")]
        let viewModel = CardsViewModel(repository: repository)
        await viewModel.load()
        repository.error = BankError.unavailable

        let result = await viewModel.setBlocked(true, cardID: repository.cards[0].id)

        XCTAssertEqual(viewModel.selectedCard?.isBlocked, false)
        XCTAssertEqual(result, .failed(BankError.unavailable.localizedDescription))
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

    func testBlockIsSaved() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let first = try await repository.fetchCards()[0]
        _ = try await repository.setCard(id: first.id, isBlocked: true)
        let cards = try await repository.fetchCards()
        XCTAssertEqual(cards.map(\.isBlocked), [true, false])
    }
}
