import BankCore
import BankSample
import BankTestSupport
import XCTest
@testable import BankBanks

@MainActor
final class BanksViewModelTests: XCTestCase {
    func testAccountsAndCardsOfABankStayTogether() async throws {
        let repository = SampleRepository()
        let overview = try await repository.fetchBanks()
        XCTAssertEqual(overview.banks.map(\.name), ["Bank", "Banco Horizonte"])
        XCTAssertEqual(overview.banks.first?.cards.count, 2)
        XCTAssertEqual(overview.invoicesTotal, Decimal(cents: 128_430))
        XCTAssertEqual(overview.total, Decimal(cents: 1_479_145))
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
        let repository = ScreenRepositoryStub()
        let viewModel = BanksViewModel(repository: repository)
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }

        repository.holdsFetches = false
        repository.balance = 20
        await viewModel.load()
        repository.releaseFetch()
        await older.value

        XCTAssertEqual(viewModel.overview?.total, 20)
    }

    func testAFailureKeepsWhatWasRead() async {
        let repository = ScreenRepositoryStub()
        let viewModel = BanksViewModel(repository: repository)
        await viewModel.load()
        repository.error = BankError.unavailable
        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
        XCTAssertNotNil(viewModel.overview)
    }
}
