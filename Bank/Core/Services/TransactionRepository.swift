import Foundation

/// Contrato para consultar e corrigir um lançamento. Fica separado do `BankRepository` porque só o detalhe precisa dele.
protocol TransactionRepository: Sendable {
    func fetchTransactionDetail(id: UUID) async throws -> TransactionDetail
    func updateTransaction(id: UUID, with edit: TransactionEdit) async throws
    /// Só o que a pessoa lançou à mão.
    func deleteTransaction(id: UUID) async throws
}
