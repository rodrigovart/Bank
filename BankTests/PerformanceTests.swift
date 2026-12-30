import BankCore
import BankTestSupport
import XCTest
@testable import Bank
@testable import BankSample
@testable import BankTransactions

/// Tempo das operações com anos de histórico.
///
/// Vale a repetição mais rápida, porque a máquina do CI oscila. Os limites têm folga: pegam uma
/// operação que ficou várias vezes mais lenta, não uma diferença de milissegundos.
@MainActor
final class PerformanceTests: XCTestCase {
    /// Uns cinco anos de uso, com cinco transações por dia.
    private static let history: [Transaction] = {
        let now = Date()
        return (0..<10_000).map { index in
            Transaction(
                id: UUID(),
                title: "Compra \(index)",
                category: TransactionCategory.defaults[index % TransactionCategory.defaults.count],
                amount: Decimal(cents: 100 + index),
                // A primeira, de agora, é uma saída: o mês atual tem gasto até na primeira hora do dia 1.
                kind: index % 4 == 3 ? .income : .expense,
                date: now.addingTimeInterval(-Double(index) * 86_400 / 5),
                source: SampleData.account
            )
        }
    }()

    func testBudgetWithYearsOfHistory() async throws {
        let now = Date()
        let month = CalendarMonth(containing: now)
        try await assertFast(within: .milliseconds(200), "Montar o orçamento") {
            let bills = MonthBills(bills: SampleData().bills, transactions: Self.history, month: month)
            let budget = MonthBudget(categories: CategoryBudgetDetail.all(
                categories: TransactionCategory.defaults, transactions: Self.history, bills: bills
            ), now: now)
            XCTAssertGreaterThan(budget.spent + (budget.withoutLimit.first?.spent ?? 0), 0)
        }
    }

    func testYearWithYearsOfHistory() async throws {
        try await assertFast(within: .milliseconds(500), "Montar o panorama do ano") {
            XCTAssertEqual(YearOverview(transactions: Self.history).closedMonths.count, 11)
        }
    }

    /// O servidor manda um mês, mas a busca pode trazer 200 lançamentos de vários.
    func testStatementListOfAMonth() async throws {
        let viewModel = try await makeStatement()
        try await assertFast(within: .milliseconds(100), "Montar a lista") {
            XCTAssertFalse(viewModel.sections.isEmpty)
        }
    }

    func testReadingAMonthOfYearsOfHistory() async throws {
        let viewModel = try await makeStatement()
        XCTAssertGreaterThan(viewModel.availableMonths.count, 60)
        try await assertFast(within: .milliseconds(100), "Ler um mês") { await viewModel.load() }
    }

    func testSearchingYearsOfHistory() async throws {
        let viewModel = try await makeStatement()
        viewModel.searchText = "compra 99"
        try await assertFast(within: .milliseconds(500), "Buscar no extrato") {
            await viewModel.search()
            XCTAssertFalse(viewModel.sections.isEmpty)
        }
    }

    func testSummaryOfAMonthByBank() async throws {
        let viewModel = try await makeStatement()
        viewModel.institution = SampleData.account.institution
        XCTAssertNotNil(viewModel.institution)
        try await assertFast(within: .milliseconds(100), "Somar o mês") {
            XCTAssertFalse(viewModel.summary.spending.isEmpty)
        }
    }

    // MARK: - Apoio

    private func makeStatement() async throws -> StatementViewModel {
        let repository = ScreenRepositoryStub()
        repository.transactions = Self.history
        let viewModel = StatementViewModel(repository: repository, typingPause: .zero)
        await viewModel.load()
        return viewModel
    }

    private func assertFast(
        within limit: Duration,
        _ name: String,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ operation: () async throws -> Void
    ) async throws {
        let clock = ContinuousClock()
        var fastest = Duration.seconds(3600)
        for _ in 0..<5 {
            fastest = min(fastest, try await clock.measure { try await operation() })
        }
        print("Desempenho: \(name): \(fastest.formatted(.units(allowed: [.milliseconds], fractionalPart: .show(length: 1))))")
        XCTAssertLessThan(fastest, limit, "\(name) ficou lento", file: file, line: line)
    }
}
