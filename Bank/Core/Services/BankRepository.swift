import Foundation

/// Contrato de acesso aos dados do banco. As Features dependem só dele;
/// a implementação (local hoje, API amanhã) é decidida no `AppContainer`.
protocol BankRepository: Sendable {
    func fetchAccount() async throws -> Account
    func fetchTransactions() async throws -> [Transaction]
    func fetchCards() async throws -> [PaymentCard]
    func setCard(id: UUID, isBlocked: Bool) async throws -> PaymentCard
    func findRecipient(key: PixKey) async throws -> PixRecipient
    func sendPix(to recipient: PixRecipient, amount: Decimal) async throws -> Transaction

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
