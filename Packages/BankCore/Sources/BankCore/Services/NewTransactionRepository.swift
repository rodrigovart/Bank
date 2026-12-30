import Foundation

/// Contrato para lançar à mão. Fica separado do `TransactionRepository` porque só a tela de lançamento novo precisa dele.
public protocol NewTransactionRepository: Sendable {
    func fetchNewTransactionOptions() async throws -> NewTransactionOptions
    /// Só registra: o saldo da conta escolhida é o que o banco informa e não muda.
    func addTransaction(_ new: NewTransaction) async throws
}
