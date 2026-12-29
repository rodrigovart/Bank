import BankDesignSystem
import XCTest
@testable import Bank

@MainActor
final class HomeViewModelTests: XCTestCase {
    func testObserveRefreshesTheMonthAfterPix() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let viewModel = HomeViewModel(repository: repository)
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }

        try await waitUntil { viewModel.overview != nil && !viewModel.isLoading }
        let before = try XCTUnwrap(viewModel.overview)

        _ = try await repository.sendPix(to: .ana, amount: 80)

        try await waitUntil { viewModel.overview?.accounts.first?.balance == before.accounts[0].balance - 80 }
        try await waitUntil { viewModel.overview?.summary.expense == before.summary.expense + 80 }
        XCTAssertEqual(viewModel.overview?.summary.balance, before.summary.balance - 80)
    }

    func testTheMonthChangesWithTheDay() async throws {
        let repository = BankRepositoryStub()
        let january = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 31, hour: 12)))
        repository.transactions = [
            Transaction(id: UUID(), title: "Feira", category: .groceries, amount: 40, kind: .expense, date: january),
        ]
        let clock = Clock(now: january)
        let viewModel = HomeViewModel(repository: repository, now: { clock.now })
        await viewModel.load()
        XCTAssertEqual(viewModel.overview?.summary.expense, 40)

        let observing = Task { await viewModel.observeDays() }
        defer { observing.cancel() }
        clock.now = january.addingTimeInterval(86_400)
        // Repete porque a tarefa pode ainda não estar ouvindo no primeiro aviso.
        try await waitUntil {
            NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
            return viewModel.overview?.summary.expense == 0
        }
    }

    func testLoadExposesErrorAndRecovers() async {
        let repository = BankRepositoryStub()
        repository.error = BankError.unavailable
        let viewModel = HomeViewModel(repository: repository)

        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
        XCTAssertFalse(viewModel.isLoading)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.overview)
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = BankRepositoryStub()
        let viewModel = HomeViewModel(repository: repository)
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 3 }

        repository.holdsFetches = false
        repository.account.balance = 20
        await viewModel.load()
        for _ in 0..<3 { repository.releaseFetch() }
        await older.value

        XCTAssertEqual(viewModel.overview?.accountsTotal, 20)
    }

    @MainActor
    private final class Clock {
        var now: Date
        init(now: Date) { self.now = now }
    }
}

final class MonthOverviewTests: XCTestCase {
    func testOnlyInvoicesToPayAppear() {
        let overview = MonthOverview(transactions: [], accounts: [SeedData.account, SeedData.secondAccount], cards: SeedData.cards)
        XCTAssertEqual(overview.openInvoices, [SeedData.cards[0]])
        XCTAssertEqual(overview.invoicesTotal, SeedData.cards[0].invoiceAmount)
        XCTAssertEqual(overview.accountsTotal, SeedData.account.balance + SeedData.secondAccount.balance)
    }

    func testTheBalanceIsNegativeWhenMoreWentOut() {
        XCTAssertEqual(summary([.groceries: 30]).balance, -30)
    }

    func testTheChartKeepsTheLargestAndAddsUpTheRest() {
        let six = summary([.groceries: 60, .restaurants: 50, .transport: 40, .health: 30, .gifts: 20, .rent: 10])
        XCTAssertEqual(six.largestSpending(restName: "Outras").largest, six.spending, "Seis cabem: não há o que juntar")
        XCTAssertEqual(six.largestSpending(restName: "Outras").rest, 0)

        let seven = summary([.groceries: 60, .restaurants: 50, .transport: 40, .health: 30, .gifts: 20, .rent: 10, .beauty: 5])
        let division = seven.largestSpending(restName: "Outras")
        XCTAssertEqual(division.largest.map(\.category), [.groceries, .restaurants, .transport, .health, .gifts])
        XCTAssertEqual(division.rest, 15)
    }

    /// Duas fatias com o mesmo nome se confundiriam no gráfico.
    func testACategoryNamedLikeTheRestJoinsIt() {
        var other = TransactionCategory.other
        other.name = "Outras"
        let summary = summary([other: 90, .groceries: 60, .restaurants: 50, .transport: 40, .health: 30, .gifts: 20, .rent: 10])
        let division = summary.largestSpending(restName: "Outras")
        XCTAssertEqual(division.largest.map(\.category), [.groceries, .restaurants, .transport, .health])
        XCTAssertEqual(division.rest, 120)
    }

    func testMonograms() {
        XCTAssertEqual(BankBadge.monogram(of: "Banco Horizonte"), "BH")
        XCTAssertEqual(BankBadge.monogram(of: "Itaú"), "It")
        XCTAssertEqual(BankBadge.monogram(of: ""), "")
    }

    private func summary(_ amounts: [TransactionCategory: Decimal]) -> StatementSummary {
        let transactions = amounts.map { category, amount in
            Transaction(id: UUID(), title: category.name, category: category, amount: amount, kind: .expense, date: Date())
        }
        return StatementSummary(transactions: transactions, month: CalendarMonth(containing: Date()))
    }
}
