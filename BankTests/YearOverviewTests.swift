import XCTest
@testable import Bank

@MainActor
final class YearOverviewTests: XCTestCase {
    private let now = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12)) ?? Date()

    func testShowsTheLastTwelveMonthsWithTheCurrentOneLast() {
        let overview = YearOverview(transactions: [
            make(50, year: 2026, month: 2), make(70, year: 2026, month: 1), make(90, year: 2027, month: 2),
        ], now: now)

        XCTAssertEqual(overview.months.count, 12)
        XCTAssertEqual(overview.months.last?.month, CalendarMonth(containing: now))
        XCTAssertEqual(overview.months.map(\.expense), [50] + Array(repeating: 0, count: 11), "Nem o 13º mês, nem o que vem")
    }

    func testTheAverageUsesOnlyMonthsThatClosed() {
        let overview = YearOverview(transactions: [
            make(1_000, year: 2027, month: 1),
            make(100, year: 2026, month: 12), make(500, .income, year: 2026, month: 12),
            // Em novembro não houve gasto, mas a pessoa já usava o app.
            make(200, year: 2026, month: 10),
        ], now: now)

        XCTAssertEqual(overview.closedMonths.count, 3)
        XCTAssertEqual(overview.closedIncome, 500)
        XCTAssertEqual(overview.closedExpense, 300)
        XCTAssertEqual(overview.closedBalance, 200)
        XCTAssertEqual(overview.averageBalance, Decimal(cents: 6_667))
        XCTAssertEqual(overview.averageExpense(in: nil), 100)
    }

    func testWithoutAClosedMonthThereIsNoAverage() {
        let overview = YearOverview(transactions: [make(40, year: 2027, month: 1)], now: now)
        XCTAssertNil(overview.averageBalance)
        XCTAssertNil(overview.averageExpense(in: nil))
        XCTAssertFalse(overview.isEmpty)
        XCTAssertTrue(YearOverview(transactions: [], now: now).isEmpty)
    }

    func testComparesAClosedMonthWithTheAverageOfTheCategory() throws {
        let overview = YearOverview(transactions: [
            make(30, .groceries, year: 2027, month: 1),
            make(300, .groceries, year: 2026, month: 12), make(900, .rent, year: 2026, month: 12),
            make(100, .groceries, year: 2026, month: 11),
        ], now: now)
        let december = try XCTUnwrap(overview.months.dropLast().last)

        XCTAssertEqual(overview.categories, [.rent, .groceries], "Da que mais pesou para a que menos pesou")
        XCTAssertEqual(overview.averageExpense(in: "groceries"), 200)
        XCTAssertEqual(overview.differenceFromAverage(in: december, categoryID: "groceries"), 100)
        XCTAssertEqual(overview.differenceFromAverage(in: december, categoryID: nil), 550)
        XCTAssertNil(overview.differenceFromAverage(in: try XCTUnwrap(overview.months.last), categoryID: nil), "Ainda não terminou")
        XCTAssertNil(overview.differenceFromAverage(in: overview.months[0], categoryID: nil), "A pessoa ainda não usava o app")
    }

    /// Com um mês só, ele é a própria média.
    func testASingleClosedMonthHasNothingToCompareWith() throws {
        let overview = YearOverview(transactions: [make(300, year: 2026, month: 12)], now: now)
        XCTAssertNil(overview.differenceFromAverage(in: try XCTUnwrap(overview.closedMonths.first), categoryID: nil))
    }

    func testInvoicesAndTransfersStayOut() {
        var invoice = make(948, year: 2026, month: 12)
        invoice.purpose = .cardBill
        XCTAssertTrue(YearOverview(transactions: [invoice], now: now).isEmpty)
    }

    /// A pessoa instala o app e vê as colunas cheias, seja qual for o dia.
    func testTheExampleFillsEveryMonth() throws {
        for (month, day) in [(1, 1), (3, 1), (3, 9), (7, 31), (12, 29)] {
            let date = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2027, month: month, day: day, hour: 23)))
            let transactions = SeedData.transactions(now: date).map { item in
                Transaction(id: UUID(), title: item.title, category: .other, amount: item.amount, kind: item.kind, date: item.date)
            }
            let overview = YearOverview(transactions: transactions, now: date)
            XCTAssertEqual(overview.closedMonths.count, 11, "\(day)/\(month)")
            XCTAssertTrue(overview.closedMonths.allSatisfy { $0.expense > 0 }, "\(day)/\(month)")
        }
    }

    // MARK: - Por conta e cartão

    func testSpendingIsSplitByAccountAndCard() {
        let account = TransactionSource(id: UUID(), kind: .account, institution: "Bank")
        let cards = (0..<2).map { _ in TransactionSource(id: UUID(), kind: .card, institution: "Bank") }
        let summary = StatementSummary(transactions: [
            make(40, source: account), make(30, source: cards[0]), make(25, source: cards[1]), make(5, source: .cash),
            make(7, source: nil), make(500, .income, source: account),
        ], month: CalendarMonth(containing: now))

        XCTAssertEqual(summary.spendingBySource.map(\.name), ["Cartão Bank", "Bank", "Conta removida", "Dinheiro"])
        XCTAssertEqual(summary.spendingBySource.map(\.amount), [55, 40, 7, 5])
        XCTAssertEqual(summary.spendingBySource.reduce(0) { $0 + $1.amount }, summary.expense)
    }

    // MARK: - Tela

    func testChoosesAMonthAndACategory() async throws {
        let repository = BankRepositoryStub()
        repository.transactions = [
            make(30, .groceries, year: 2027, month: 1), make(900, .rent, year: 2026, month: 12),
        ]
        let now = now
        let viewModel = YearViewModel(repository: LocalYearRepository(bank: repository, now: { now }))
        await viewModel.load()
        XCTAssertEqual(viewModel.selected?.expense, 30)
        XCTAssertTrue(viewModel.isCurrentMonthSelected)

        viewModel.selectMonth(CalendarMonth(containing: now).previous)
        viewModel.categoryID = "rent"
        XCTAssertEqual(viewModel.selected?.expense, 900)
        XCTAssertFalse(viewModel.isCurrentMonthSelected)
        XCTAssertEqual(viewModel.category, .rent)

        // O último gasto da categoria mudou para outra: sem o botão dela, o filtro ficaria preso.
        repository.transactions.removeLast()
        await viewModel.load()
        XCTAssertNil(viewModel.categoryID)
        XCTAssertEqual(viewModel.selected?.month, CalendarMonth(containing: now).previous)
    }

    func testTheCurrentMonthFollowsTheCalendar() async throws {
        let repository = BankRepositoryStub()
        repository.transactions = [make(30, year: 2027, month: 1)]
        let clock = Clock(now: now)
        let viewModel = YearViewModel(repository: LocalYearRepository(bank: repository, now: { clock.now }))
        await viewModel.load()
        viewModel.selectMonth(CalendarMonth(containing: now))

        clock.now = now.addingTimeInterval(86_400 * 30)
        await viewModel.load()
        XCTAssertEqual(viewModel.selected?.month, CalendarMonth(containing: clock.now))
        XCTAssertEqual(viewModel.selected?.expense, 0)
    }

    func testAnErrorIsShownAndRecovers() async {
        let repository = BankRepositoryStub()
        repository.error = BankError.unavailable
        let viewModel = YearViewModel(repository: LocalYearRepository(bank: repository))
        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.overview)
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = BankRepositoryStub()
        let now = now
        let viewModel = YearViewModel(repository: LocalYearRepository(bank: repository, now: { now }))
        repository.holdsFetches = true

        let old = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }
        repository.transactions = [make(30, year: 2027, month: 1)]
        repository.holdsFetches = false
        await viewModel.load()
        repository.releaseFetch()
        await old.value

        XCTAssertEqual(viewModel.selected?.expense, 30)
    }

    // MARK: - Apoio

    private func make(
        _ amount: Decimal, _ category: TransactionCategory = .other, _ kind: TransactionKind = .expense, year: Int, month: Int
    ) -> Transaction {
        let date = Calendar.current.date(from: DateComponents(year: year, month: month, day: 5, hour: 12)) ?? now
        return Transaction(id: UUID(), title: "Teste", category: category, amount: amount, kind: kind, date: date)
    }

    private func make(_ amount: Decimal, _ kind: TransactionKind, year: Int, month: Int) -> Transaction {
        make(amount, .other, kind, year: year, month: month)
    }

    private func make(_ amount: Decimal, _ kind: TransactionKind = .expense, source: TransactionSource?) -> Transaction {
        Transaction(id: UUID(), title: "Teste", category: .other, amount: amount, kind: kind, date: now, source: source)
    }
}
