import BankCore
import BankSample
import Foundation

/// As telas que só leem, controladas pelo teste: devolve o que for configurado ou falha.
/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
public final class ScreenRepositoryStub: HomeRepository, StatementRepository, BanksRepository, YearRepository, BudgetRepository {
    public var error: Error?
    /// Da mais nova para a mais antiga.
    public var transactions: [Transaction] = []
    public var categories = TransactionCategory.defaults
    public var balance: Decimal = 100
    public var now: @MainActor () -> Date = { Date() }
    /// Ligado, cada busca lê os dados e só responde em `releaseFetch()`: simula uma resposta atrasada.
    public var holdsFetches = false
    private var heldFetches: [CheckedContinuation<Void, Never>] = []
    public var heldFetchCount: Int { heldFetches.count }

    public init() {}

    public func fetchHome() async throws -> MonthOverview {
        let month = CalendarMonth(containing: now())
        return try await respond(with: MonthOverview(
            month: month,
            summary: StatementSummary(transactions: transactions, month: month),
            banks: BanksOverview(total: balance, accounts: [], invoices: [])
        ))
    }

    public func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement {
        try await respond(with: MonthStatement(month: month, transactions: transactions, now: now()))
    }

    public func searchTransactions(_ text: String) async throws -> StatementSearch {
        try await respond(with: StatementSearch(text, in: transactions))
    }

    public func fetchBanks() async throws -> ConnectedBanks {
        try await respond(with: ConnectedBanks(total: balance, banks: []))
    }

    public func fetchYear() async throws -> YearOverview {
        try await respond(with: YearOverview(transactions: transactions, now: now()))
    }

    public func fetchBudget() async throws -> MonthBudget {
        try await respond(with: MonthBudget(categories: budgetDetails, now: now()))
    }

    public func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail {
        guard let detail = try await respond(with: budgetDetails).first(where: { $0.line.id == id }) else {
            throw BankError.categoryNotFound
        }
        return detail
    }

    /// Responde a busca presa há mais tempo.
    public func releaseFetch() {
        heldFetches.removeFirst().resume()
    }

    public nonisolated func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }

    private var budgetDetails: [CategoryBudgetDetail] {
        let bills = MonthBills(bills: [], transactions: transactions, month: CalendarMonth(containing: now()))
        return CategoryBudgetDetail.all(categories: categories, transactions: transactions, bills: bills)
    }

    private func respond<Value>(with value: Value) async throws -> Value {
        let error = error
        if holdsFetches { await withCheckedContinuation { heldFetches.append($0) } }
        if let error { throw error }
        return value
    }
}
