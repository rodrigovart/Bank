import Foundation

/// Contrato de leitura dos dados do banco. As Features dependem só dele;
/// a implementação (local hoje, API amanhã) é decidida no `AppContainer`.
///
/// Cada ação fica em um contrato próprio, como `NewTransactionRepository`: quem só mostra não alcança.
protocol BankRepository: Sendable {
    /// Com a principal primeiro.
    func fetchAccounts() async throws -> [Account]
    func fetchTransactions() async throws -> [Transaction]
    func fetchCards() async throws -> [PaymentCard]

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
