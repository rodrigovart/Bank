import XCTest
@testable import Bank

@MainActor
final class StatementTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }()

    private func date(_ text: String) -> Date {
        try! Date(text + "-03:00", strategy: .iso8601)
    }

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

    private func makeViewModel(_ bank: BankRepositoryStub) -> StatementViewModel {
        StatementViewModel(repository: LocalStatementRepository(bank: bank), typingPause: .zero)
    }

    func testGroupsByLocalDayNewestFirst() {
        // 23h50 e 0h10 são dias diferentes em São Paulo, mas o mesmo dia em UTC.
        let late = transaction(at: date("2026-03-10T23:50:00"))
        let early = transaction(at: date("2026-03-11T00:10:00"))
        let noon = transaction(at: date("2026-03-11T12:00:00"))

        let sections = StatementSection.group([late, noon, early], calendar: calendar)

        XCTAssertEqual(sections.map(\.transactions), [[noon, early], [late]])
    }

    func testDayTitles() {
        let now = date("2026-01-02T09:00:00")
        func title(_ day: String) -> String {
            StatementSection.group([transaction(at: date(day))], calendar: calendar)[0].title(now: now, calendar: calendar)
        }
        XCTAssertEqual(title("2026-01-02T01:00:00"), "Hoje")
        XCTAssertEqual(title("2026-01-01T23:00:00"), "Ontem")
        XCTAssertEqual(title("2025-12-20T10:00:00"), "20 de dezembro de 2025")
    }

    /// A escolha da pessoa vale mais que a regra, nos dois sentidos.
    func testThePersonDecidesWhatCounts() {
        let day = date("2026-03-10T10:00:00")
        var refund = transaction("Reembolso", .groceries, 100, at: day)
        refund.countsInTotalsChoice = false
        var bill = transaction("Fatura", .other, 40, purpose: .cardBill, at: day)
        XCTAssertEqual(bill.label, "Fatura do cartão")
        bill.countsInTotalsChoice = true
        XCTAssertEqual(bill.label, TransactionCategory.other.name)

        let summary = StatementSummary(transactions: [refund, bill], month: CalendarMonth(containing: day, calendar: calendar))
        XCTAssertEqual(summary.expense, 40)
        XCTAssertEqual(summary.spending.map(\.category), [.other])
    }

    func testSummaryAddsOnlyItsMonth() {
        let summary = StatementSummary(transactions: [
            transaction("Mercado", .groceries, 100, at: date("2026-03-30T10:00:00")),
            transaction("Feira", .groceries, 50, at: date("2026-03-05T10:00:00")),
            transaction("Ônibus", .transport, 20, at: date("2026-03-20T10:00:00")),
            transaction("Salário", .other, 900, .income, at: date("2026-03-05T08:00:00")),
            // Primeiro e último instantes do mês entram; os vizinhos, não. Em UTC, 31/3 às 23h59 já é abril.
            transaction("Dia 1", .health, 7, at: date("2026-03-01T00:00:00")),
            transaction("Dia 31", .health, 3, at: date("2026-03-31T23:59:59")),
            transaction("Fevereiro", .rent, 999, at: date("2026-02-28T23:59:59")),
            transaction("Abril", .rent, 999, at: date("2026-04-01T00:00:00")),
        ], month: CalendarMonth(containing: date("2026-03-15T12:00:00"), calendar: calendar))


        XCTAssertEqual(summary.income, 900)
        XCTAssertEqual(summary.expense, 180)
        XCTAssertEqual(summary.spending, [
            CategorySpending(category: .groceries, amount: 150),
            CategorySpending(category: .transport, amount: 20),
            CategorySpending(category: .health, amount: 10),
        ])
    }

    func testPendingPurchaseAlreadyCounts() {
        var purchase = transaction("Padaria", .restaurants, 38, at: Date())
        purchase.isPending = true
        let summary = StatementSummary(transactions: [purchase], month: CalendarMonth(containing: Date()))
        XCTAssertEqual(summary.expense, 38)
        XCTAssertEqual(summary.spending, [CategorySpending(category: .restaurants, amount: 38)])
    }

    /// Outro nome faria as transações já gravadas voltarem a contar nas somas.
    func testStoredPurposesKeepTheirNames() {
        XCTAssertEqual(TransactionPurpose(rawValue: "regular"), .regular)
        XCTAssertEqual(TransactionPurpose(rawValue: "cardBill"), .cardBill)
        XCTAssertEqual(TransactionPurpose(rawValue: "ownTransfer"), .ownTransfer)
    }

    func testIncomeHasNoCategory() {
        XCTAssertEqual(transaction("Salário", .other, 900, .income, at: Date()).label, "Entrada")
        XCTAssertEqual(transaction("Livraria", .gifts, at: Date()).label, "Presentes")
        XCTAssertEqual(transaction("Fatura", .other, purpose: .cardBill, at: Date()).label, "Fatura do cartão")
    }

    func testBillsAndOwnTransfersStayOutOfTheTotals() async {
        let repository = BankRepositoryStub()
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

    func testMonthNameShowsTheYearOnlyWhenItIsAnother() {
        let now = date("2026-01-02T09:00:00")
        let december = CalendarMonth(containing: date("2025-12-31T23:59:59"), calendar: calendar)
        XCTAssertEqual(december.name(now: now), "dezembro de 2025")
        XCTAssertEqual(december.title(now: now), "Dezembro de 2025")
        XCTAssertEqual(CalendarMonth(containing: now, calendar: calendar).title(now: now), "Janeiro")
    }

    func testChoosingAMonthChangesTheListAndTheSummary() async throws {
        let currentMonth = CalendarMonth(containing: Date())
        let earlier = currentMonth.start.addingTimeInterval(-1)
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
        repository.transactions = [transaction("Hotel", at: CalendarMonth(containing: Date()).start.addingTimeInterval(-1))]
        let viewModel = makeViewModel(repository)
        await viewModel.load()
        XCTAssertTrue(viewModel.sections.isEmpty)

        viewModel.searchText = "hotel"
        await viewModel.search()
        XCTAssertEqual(viewModel.filteredTransactions.map(\.title), ["Hotel"])
    }

    func testSearchIgnoresAccentsAndMatchesCategory() async {
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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

    /// Dólar somado a real daria um número que não existe.
    func testAnotherCurrencyStaysOutOfTheTotals() {
        var hotel = transaction("Hotel", .entertainment, 200, at: Date())
        hotel.currency = "USD"
        let summary = StatementSummary(
            transactions: [hotel, transaction(at: Date())], month: CalendarMonth(containing: Date())
        )
        XCTAssertEqual(summary.expense, 10)
        XCTAssertEqual(summary.foreignCount, 1)
        XCTAssertEqual(hotel.formattedAmount.filter { !$0.isWhitespace }, "-US$200,00")
    }

    /// Trocar de mês duas vezes seguidas: a resposta do primeiro chega por último e não pode aparecer.
    func testASlowMonthDoesNotReplaceTheOneChosenAfter() async throws {
        let current = CalendarMonth(containing: Date())
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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
        let repository = BankRepositoryStub()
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
