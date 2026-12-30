import Foundation

/// Contrato de leitura dos dados do banco. As Features dependem só dele;
/// a implementação (local hoje, API amanhã) é decidida no `AppContainer`.
///
/// O que move dinheiro ou muda um cartão fica em `PixRepository` e `CardRepository`: quem só mostra não alcança.
protocol BankRepository: Sendable {
    /// A conta principal, de onde sai o Pix.
    func fetchAccount() async throws -> Account
    /// Todas, com a principal primeiro.
    func fetchAccounts() async throws -> [Account]
    func fetchTransactions() async throws -> [Transaction]
    func fetchCards() async throws -> [PaymentCard]

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
