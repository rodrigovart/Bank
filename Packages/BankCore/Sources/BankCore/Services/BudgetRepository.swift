import Foundation

/// O orçamento do mês atual.
public protocol BudgetRepository: Sendable {
    func fetchBudget() async throws -> MonthBudget
    func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
