import Foundation

/// Os dados das telas, lidos e gravados no Bank-BFF. Nada fica guardado no aparelho.
final class BFFRepository: Sendable {
    private let client: BankClient
    private let broadcaster = ChangeBroadcaster()

    init(client: BankClient) {
        self.client = client
    }

    func changes() -> AsyncStream<Void> { broadcaster.stream() }

    /// Avisa mesmo quando falha: se a conexão caiu no meio, a mudança pode ter sido gravada, e as telas leem de novo.
    private func change(_ action: () async throws -> Void) async throws {
        defer { broadcaster.send() }
        try await action()
    }
}

extension BFFRepository: StatementRepository {
    func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement {
        try MonthStatement(try await client.statement(month: BFF.text(for: month)))
    }

    func searchTransactions(_ text: String) async throws -> StatementSearch {
        try StatementSearch(try await client.search(String(text.prefix(StatementSearch.maximumTextLength))))
    }
}

extension BFFRepository: HomeRepository {
    func fetchHome() async throws -> MonthOverview { try MonthOverview(try await client.home()) }
}

extension BFFRepository: YearRepository {
    func fetchYear() async throws -> YearOverview { try YearOverview(try await client.year()) }
}

extension BFFRepository: BudgetRepository {
    func fetchBudget() async throws -> MonthBudget { try MonthBudget(try await client.budget()) }

    func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail {
        try CategoryBudgetDetail(try await client.budget(categoryID: id))
    }
}

extension BFFRepository: TransactionRepository {
    func fetchTransactionDetail(id: UUID) async throws -> TransactionDetail {
        try TransactionDetail(try await client.transaction(id: id))
    }

    func updateTransaction(id: UUID, with edit: TransactionEdit) async throws {
        try await change { try await client.updateTransaction(id: id, BFF.TransactionChoices(edit)) }
    }

    func deleteTransaction(id: UUID) async throws {
        try await change { try await client.deleteTransaction(id: id) }
    }
}
