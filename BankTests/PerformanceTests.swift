import SwiftData
import XCTest
@testable import Bank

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
                source: SeedData.account.source
            )
        }
    }()

    func testLoadingYearsOfHistory() async throws {
        let repository = try makeRepository()
        try await assertFast(within: .seconds(5), "Buscar o histórico") {
            let transactions = try await repository.fetchTransactions()
            XCTAssertGreaterThanOrEqual(transactions.count, Self.history.count)
        }
    }

    func testSendingPixWithYearsOfHistory() async throws {
        let repository = try makeRepository()
        try await assertFast(within: .milliseconds(100), "Enviar um Pix") {
            _ = try await repository.sendPix(to: .ana, amount: 1)
        }
    }

    func testCorrectingATransactionWithYearsOfHistory() async throws {
        let repository = try makeRepository()
        let id = try XCTUnwrap(Self.history.last).id
        try await assertFast(within: .milliseconds(200), "Abrir e corrigir um lançamento") {
            _ = try await repository.fetchTransactionDetail(id: id)
            let edit = TransactionEdit(categoryID: "gifts", countsInTotals: true, placeRule: .set)
            try await repository.updateTransaction(id: id, with: edit)
        }
    }

    func testAddingAnEntryWithYearsOfHistory() async throws {
        let repository = try makeRepository()
        try await assertFast(within: .milliseconds(300), "Lançar à mão") {
            try await repository.addTransaction(NewTransaction(
                title: "Feira", amount: 45, kind: .expense, categoryID: "groceries", sourceID: TransactionSource.cash.id, date: Date()
            ))
        }
    }

    func testPayingABillWithYearsOfHistory() async throws {
        let repository = try makeRepository()
        let bill = RecurringBill.sample()
        try await repository.addBill(bill)
        var isPaid = false
        try await assertFast(within: .milliseconds(300), "Marcar uma conta fixa") {
            isPaid.toggle()
            try await repository.setBill(id: bill.id, isPaid: isPaid)
        }
    }

    func testSuggestingABillWithYearsOfHistory() async throws {
        let repository = try makeRepository()
        try await assertFast(within: .seconds(2), "Procurar um gasto que se repete") {
            _ = try await repository.fetchBillSuggestion()
        }
    }

    func testBudgetWithYearsOfHistory() async throws {
        let now = Date()
        let month = CalendarMonth(containing: now)
        try await assertFast(within: .milliseconds(200), "Montar o orçamento") {
            let bills = MonthBills(bills: SeedData.bills, transactions: Self.history, month: month)
            let budget = MonthBudget(categories: TransactionCategory.defaults, transactions: Self.history, bills: bills, now: now)
            XCTAssertGreaterThan(budget.spent + (budget.withoutLimit.first?.spent ?? 0), 0)
        }
    }

    func testYearWithYearsOfHistory() async throws {
        try await assertFast(within: .milliseconds(500), "Montar o panorama do ano") {
            XCTAssertEqual(YearOverview(transactions: Self.history).closedMonths.count, 11)
        }
    }

    /// A busca diária relê um ano inteiro e quase tudo já existe.
    func testImportingAYearIntoYearsOfHistory() async throws {
        let repository = try makeRepository()
        let year = Self.history.prefix(1_825).enumerated().map { index, transaction in
            ImportedTransaction(
                externalID: "\(index)", title: transaction.title, amount: transaction.amount, kind: transaction.kind,
                date: transaction.date, source: SeedData.account.source
            )
        }
        try await assertFast(within: .seconds(5), "Receber um ano de lançamentos") {
            try await repository.importTransactions(year)
        }
        let count = try await repository.fetchTransactions().count
        XCTAssertEqual(count, Self.history.count + year.count)
    }

    /// A cada repetição, as mesmas transações vão para outra categoria.
    func testDeletingACategoryWithYearsOfHistory() async throws {
        let repository = try makeRepository()
        var remaining = TransactionCategory.defaults.filter { $0 != .other }.map(\.id)
        try await assertFast(within: .seconds(5), "Apagar uma categoria") {
            let id = remaining.removeFirst()
            try await repository.deleteCategory(id: id, movingTransactionsTo: try XCTUnwrap(remaining.first))
        }
    }

    func testStatementListWithYearsOfHistory() async throws {
        let viewModel = try await makeStatement()
        try await assertFast(within: .milliseconds(500), "Montar a lista") {
            XCTAssertFalse(viewModel.sections.isEmpty)
        }
    }

    func testMonthsOfYearsOfHistory() async throws {
        let viewModel = try await makeStatement()
        try await assertFast(within: .milliseconds(100), "Listar os meses") {
            XCTAssertGreaterThan(viewModel.availableMonths.count, 60)
        }
    }

    func testSearchingYearsOfHistory() async throws {
        let viewModel = try await makeStatement()
        viewModel.searchText = "compra 99"
        try await assertFast(within: .milliseconds(500), "Buscar no extrato") {
            XCTAssertFalse(viewModel.sections.isEmpty)
        }
    }

    func testSummaryOfYearsOfHistory() async throws {
        let viewModel = try await makeStatement()
        try await assertFast(within: .milliseconds(100), "Somar o mês") {
            XCTAssertFalse(viewModel.summary.spending.isEmpty)
        }
    }

    func testFilteringYearsOfHistoryByBank() async throws {
        let viewModel = try await makeStatement()
        viewModel.institution = SeedData.account.institution
        XCTAssertNotNil(viewModel.institution)
        try await assertFast(within: .milliseconds(500), "Filtrar por banco") {
            XCTAssertFalse(viewModel.sections.isEmpty)
            XCTAssertFalse(viewModel.summary.spending.isEmpty)
        }
    }

    // MARK: - Apoio

    private func makeRepository() throws -> SwiftDataBankRepository {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        addTeardownBlock {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }
        let container = try BankStore.makeContainer(url: url)
        let context = ModelContext(container)
        context.insert(AccountRecord(SeedData.account, isMain: true))
        Self.history.forEach { context.insert(TransactionRecord($0)) }
        try context.save()
        return SwiftDataBankRepository(modelContainer: container)
    }

    private func makeStatement() async throws -> StatementViewModel {
        let repository = BankRepositoryStub()
        repository.transactions = Self.history
        let viewModel = StatementViewModel(repository: repository)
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
