import BankCore
import BankTestSupport
import XCTest
@testable import BankTransactions

@MainActor
final class StatementTests: XCTestCase {
    private func transaction(
        _ title: String = "Compra",
        _ category: TransactionCategory = .other,
        _ amount: Decimal = 10,
        _ kind: TransactionKind = .expense,
        from source: TransactionSource? = nil,
        purpose: TransactionPurpose = .regular,
        at date: Date
    ) -> Transaction {
        Transaction(id: UUID(), title: title, category: category, amount: amount, kind: kind, date: date, source: source, purpose: purpose)
    }

    private func makeViewModel(_ bank: ScreenRepositoryStub) -> StatementViewModel {
        StatementViewModel(repository: bank, typingPause: .zero)
    }

    func testBillsAndOwnTransfersStayOutOfTheTotals() async {
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            transaction("Mercado", .groceries, 100, at: Date()),
            transaction("Salário", .other, 900, .income, at: Date()),
            transaction("Fatura", .other, 500, purpose: .cardBill, at: Date()),
            transaction("Saiu daqui", .other, 200, purpose: .ownTransfer, at: Date()),
            transaction("Entrou ali", .other, 200, .income, purpose: .ownTransfer, at: Date()),
        ]
        let viewModel = makeViewModel(repository)
        await viewModel.load()

        XCTAssertEqual(viewModel.summary.expense, 100)
        XCTAssertEqual(viewModel.summary.income, 900)
        XCTAssertEqual(viewModel.summary.spending, [CategorySpending(category: .groceries, amount: 100)])
        // Elas continuam na lista, e a busca as acha pelo que são.
        XCTAssertEqual(viewModel.filteredTransactions.count, 5)
        viewModel.searchText = "suas contas"
        await viewModel.search()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Saiu daqui", "Entrou ali"])
    }

    func testChoosingAMonthChangesTheListAndTheSummary() async throws {
        let currentMonth = CalendarMonth(containing: Date())
        let earlier = currentMonth.start.addingTimeInterval(-1)
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            transaction("Atual", .restaurants, 30, at: Date()),
            transaction("Anterior", .rent, 80, at: earlier),
        ]
        let viewModel = makeViewModel(repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.month, currentMonth)
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Atual"])

        await viewModel.selectMonth(CalendarMonth(containing: earlier))
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Anterior"])
        XCTAssertEqual(viewModel.summary.expense, 80)

        await viewModel.selectMonth(currentMonth)
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Atual"])
    }

    func testAvailableMonthsAreUniqueNewestFirstAndIncludeTheCurrent() async {
        let currentMonth = CalendarMonth(containing: Date())
        let earlier = CalendarMonth(containing: currentMonth.start.addingTimeInterval(-1))
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            transaction(at: earlier.start),
            transaction(at: earlier.end.addingTimeInterval(-1)),
        ]
        let viewModel = makeViewModel(repository)
        XCTAssertEqual(viewModel.availableMonths, [currentMonth])

        await viewModel.load()
        XCTAssertEqual(viewModel.availableMonths, [currentMonth, earlier])
    }

    func testSearchLooksInEveryMonth() async {
        let repository = ScreenRepositoryStub()
        repository.transactions = [transaction("Hotel", at: CalendarMonth(containing: Date()).start.addingTimeInterval(-1))]
        let viewModel = makeViewModel(repository)
        await viewModel.load()
        XCTAssertTrue(viewModel.sections.isEmpty)

        viewModel.searchText = "hotel"
        await viewModel.search()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Hotel"])
    }

    func testSearchIgnoresAccentsAndMatchesCategory() async {
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            transaction("Padaria", .restaurants, at: Date()),
            transaction("Farmácia", .health, at: Date()),
        ]
        let viewModel = makeViewModel(repository)
        await viewModel.load()

        viewModel.searchText = "farmacia"
        await viewModel.search()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Farmácia"])
        viewModel.searchText = "restaurante"
        await viewModel.search()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Padaria"])
    }

    func testFilterDoesNotChangeTheSummary() async {
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            transaction("Compra", .restaurants, 30, at: Date()),
            transaction("Pix", .other, 80, .income, at: Date()),
        ]
        let viewModel = makeViewModel(repository)
        await viewModel.load()

        viewModel.selectedKind = .income
        XCTAssertEqual(viewModel.sections.flatMap(\.transactions).map(\.title), ["Pix"])
        XCTAssertEqual(viewModel.summary.expense, 30)
    }

    func testChoosingABankFiltersTheListAndTheSummary() async {
        let account = TransactionSource(id: UUID(), kind: .account, institution: "Banco Azul")
        let card = TransactionSource(id: UUID(), kind: .card, institution: "Banco Azul")
        let other = TransactionSource(id: UUID(), kind: .account, institution: "Água Clara")
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            transaction("Conta", .rent, 30, from: account, at: Date()),
            transaction("Cartão", .restaurants, 20, from: card, at: Date()),
            transaction("Outro", .health, 80, from: other, at: Date()),
            transaction("Sem conta", .other, 5, at: Date()),
        ]
        let viewModel = makeViewModel(repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.institutions, ["Água Clara", "Banco Azul"])
        XCTAssertEqual(viewModel.summary.expense, 135)

        viewModel.institution = "Banco Azul"
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Conta", "Cartão"])
        XCTAssertEqual(viewModel.summary.expense, 50)

        viewModel.searchText = "cartao banco"
        await viewModel.search()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Cartão"])

        // O banco saiu do app: sem o botão dele, a lista não pode ficar presa ao filtro.
        viewModel.searchText = ""
        await viewModel.search()
        repository.transactions.removeAll { $0.source?.institution == "Banco Azul" }
        await viewModel.load()
        XCTAssertNil(viewModel.institution)
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Outro", "Sem conta"])
    }

    /// Trocar de mês duas vezes seguidas: a resposta do primeiro chega por último e não pode aparecer.
    func testASlowMonthDoesNotReplaceTheOneChosenAfter() async throws {
        let current = CalendarMonth(containing: Date())
        let repository = ScreenRepositoryStub()
        repository.transactions = [transaction("Atual", at: Date()), transaction("Anterior", at: current.previous.start)]
        let viewModel = makeViewModel(repository)
        await viewModel.load()

        repository.holdsFetches = true
        let slow = Task { await viewModel.selectMonth(current.previous) }
        try await waitUntil { repository.heldFetchCount == 1 }
        XCTAssertNil(viewModel.statement, "O mês antigo não pode ficar com o nome do novo")
        XCTAssertEqual(viewModel.month, current.previous)

        repository.holdsFetches = false
        await viewModel.selectMonth(current)
        repository.releaseFetch()
        await slow.value
        XCTAssertEqual(viewModel.month, current)
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Atual"])
    }

    func testASlowSearchDoesNotReplaceANewerOne() async throws {
        let repository = ScreenRepositoryStub()
        repository.transactions = [transaction("Hotel", at: Date()), transaction("Padaria", at: Date())]
        let viewModel = makeViewModel(repository)
        repository.holdsFetches = true
        viewModel.searchText = "hotel"
        let slow = Task { await viewModel.search() }
        try await waitUntil { repository.heldFetchCount == 1 }

        repository.holdsFetches = false
        viewModel.searchText = "padaria"
        await viewModel.search()
        repository.releaseFetch()
        await slow.value
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Padaria"])
    }

    func testRefreshingASearchThatFailsKeepsWhatWasFound() async {
        let repository = ScreenRepositoryStub()
        repository.transactions = [transaction("Hotel", at: Date())]
        let viewModel = makeViewModel(repository)
        viewModel.searchText = "hotel"
        await viewModel.search()

        repository.error = BankError.unavailable
        await viewModel.findTransactions()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Hotel"])
        XCTAssertNotNil(viewModel.searchErrorMessage)

        // Os do outro texto não podem ficar com o nome deste.
        viewModel.searchText = "padaria"
        await viewModel.search()
        XCTAssertNil(viewModel.results)
    }

    func testAFailedSearchIsNotAnEmptyResult() async {
        let repository = ScreenRepositoryStub()
        repository.error = BankError.unavailable
        let viewModel = makeViewModel(repository)
        viewModel.searchText = "hotel"
        await viewModel.search()
        XCTAssertNil(viewModel.results)
        XCTAssertNotNil(viewModel.searchErrorMessage)
        viewModel.searchText = " "
        await viewModel.search()
        XCTAssertFalse(viewModel.isSearching)
        XCTAssertNil(viewModel.searchErrorMessage)
    }

    func testLateFailureDoesNotReplaceANewerResponse() async throws {
        let repository = ScreenRepositoryStub()
        let viewModel = makeViewModel(repository)
        repository.error = BankError.unavailable
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }

        repository.holdsFetches = false
        repository.error = nil
        await viewModel.load()
        repository.releaseFetch()
        await older.value

        XCTAssertNil(viewModel.errorMessage)
    }
}
