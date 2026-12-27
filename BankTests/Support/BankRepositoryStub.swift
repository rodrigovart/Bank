import Foundation
@testable import Bank

/// Repositório controlado pelo teste: devolve o que for configurado ou falha.
final class BankRepositoryStub: BankRepository, @unchecked Sendable {
    var error: Error?
    var account = Account(id: UUID(), holderName: "Teste", agency: "0001", number: "1-0", balance: 100, creditLimit: 0)
    var transactions: [Transaction] = []
    var cards: [BankCard] = []
    var setCardDelay: Duration = .zero
    private(set) var sentPixCount = 0
    private(set) var setCardCount = 0

    func fetchAccount() async throws -> Account {
        if let error { throw error }
        return account
    }

    func fetchTransactions() async throws -> [Transaction] {
        if let error { throw error }
        return transactions
    }

    func fetchCards() async throws -> [BankCard] {
        if let error { throw error }
        return cards
    }

    func findRecipient(key: PixKey) async throws -> PixRecipient {
        if let error { throw error }
        return PixRecipient(name: "Teste", institution: "Banco Teste", key: key)
    }

    func sendPix(to recipient: PixRecipient, amount: Decimal) async throws -> Transaction {
        if let error { throw error }
        sentPixCount += 1
        return Transaction(id: UUID(), title: recipient.name, category: .pix, amount: amount, kind: .expense, date: Date())
    }

    /// No `MainActor`, como os testes: duas chamadas simultâneas não disputam `cards`.
    @MainActor
    func setCard(id: UUID, isBlocked: Bool) async throws -> BankCard {
        setCardCount += 1
        try await Task.sleep(for: setCardDelay)
        if let error { throw error }
        guard let index = cards.firstIndex(where: { $0.id == id }) else { throw BankError.cardNotFound }
        cards[index].isBlocked = isBlocked
        return cards[index]
    }

    func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }
}
