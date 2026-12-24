import Foundation

/// Contrato de acesso aos dados do banco. As Features dependem só dele;
/// a implementação (mock hoje, API amanhã) é decidida no `AppContainer`.
protocol BankRepository {
    func fetchAccount() async throws -> Account
    func fetchTransactions() async throws -> [Transaction]
    func fetchCards() async throws -> [BankCard]
    func sendPix(key: String, amount: Decimal) async throws -> Transaction
}
