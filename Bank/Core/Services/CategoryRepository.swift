import Foundation

/// Contrato para consultar e mudar as categorias. Fica separado do `BankRepository` porque só os Ajustes precisam dele.
protocol CategoryRepository: Sendable {
    /// Na ordem em que aparecem nas listas.
    func fetchCategories() async throws -> [TransactionCategory]
    func addCategory(_ category: TransactionCategory) async throws
    func updateCategory(_ category: TransactionCategory) async throws
    func fetchDeletion(ofCategory id: String) async throws -> CategoryDeletion
    /// As transações da categoria apagada passam para `destinationID`: nenhuma fica sem categoria.
    func deleteCategory(id: String, movingTransactionsTo destinationID: String) async throws

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
