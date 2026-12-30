import XCTest
@testable import Bank

@MainActor
final class BanksViewModelTests: XCTestCase {
    func testAccountsAndCardsOfABankStayTogether() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let overview = try await repository.fetchBanks()
        XCTAssertEqual(overview.banks.map(\.name), [SeedData.account.institution, SeedData.secondAccount.institution])
        XCTAssertEqual(overview.banks.first?.cards.count, SeedData.cards.count)
        XCTAssertEqual(overview.invoicesTotal, SeedData.cards[0].invoiceAmount)
        XCTAssertEqual(overview.total, SeedData.account.balance + SeedData.secondAccount.balance)
    }

    func testOtherCurrenciesStayOutOfTheInvoices() {
        func card(_ amount: Decimal, _ currency: String) -> CardStatus {
            let id = UUID()
            return CardStatus(id: id, name: "Cartão", invoice: CardInvoice(id: id, bank: "A", cardName: "Cartão", amount: amount, currency: currency))
        }
        let bank = ConnectedBank(id: "a", name: "A", accounts: [], cards: [card(10, "BRL"), card(99, "USD")])
        XCTAssertEqual(ConnectedBanks(total: 0, banks: [bank]).invoicesTotal, 10)
    }

    func testLimitFraction() {
        func fraction(_ used: Decimal?, of limit: Decimal?) -> Double? {
            CardStatus(id: UUID(), name: "Cartão", limit: limit, usedLimit: used).usedLimitFraction
        }
        XCTAssertEqual(fraction(250, of: 1_000), 0.25)
        XCTAssertEqual(fraction(1_200, of: 1_000), 1)
        XCTAssertNil(fraction(10, of: 0))
        XCTAssertNil(fraction(10, of: nil))
        XCTAssertNil(fraction(nil, of: 10))
    }

    func testStateText() throws {
        let now = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12)))
        func text(_ state: ConnectedBank.State, daysAgo: Double?) -> String {
            let date = daysAgo.map { now.addingTimeInterval(-86_400 * $0) }
            return ConnectedBank(id: "a", name: "A", state: state, updatedAt: date, accounts: [], cards: []).stateText(now: now)
        }
        XCTAssertEqual(text(.connected, daysAgo: 0), "Atualizado hoje")
        XCTAssertEqual(text(.connected, daysAgo: nil), "Esperando os primeiros dados")
        XCTAssertEqual(text(.updating, daysAgo: 1), "Atualizando agora")
        XCTAssertEqual(text(.outdated, daysAgo: 1), "Sem dados novos. Atualizado ontem")
        XCTAssertEqual(text(.needsReconnection, daysAgo: 5), "Precisa reconectar. Atualizado em 25 de dezembro")
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = BankRepositoryStub()
        let viewModel = BanksViewModel(repository: LocalBanksRepository(bank: repository))
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 2 }

        repository.holdsFetches = false
        repository.account.balance = 20
        await viewModel.load()
        for _ in 0..<2 { repository.releaseFetch() }
        await older.value

        XCTAssertEqual(viewModel.overview?.total, 20)
    }

    func testAFailureKeepsWhatWasRead() async {
        let repository = BankRepositoryStub()
        let viewModel = BanksViewModel(repository: LocalBanksRepository(bank: repository))
        await viewModel.load()
        repository.error = BankError.unavailable
        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
        XCTAssertNotNil(viewModel.overview)
    }
}
