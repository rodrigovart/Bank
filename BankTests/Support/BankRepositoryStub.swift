import Foundation
@testable import Bank

/// Repositório controlado pelo teste: devolve o que for configurado ou falha.
/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class BankRepositoryStub: BankRepository, PixRepository, CardRepository {
    var error: Error?
    var account = Account(id: UUID(), institution: "Teste", holderName: "Teste", agency: "0001", number: "1-0", balance: 100, creditLimit: 0)
    var transactions: [Transaction] = []
    var cards: [PaymentCard] = []
    var setCardDelay: Duration = .zero
    private(set) var sentPixCount = 0
    private(set) var setCardCount = 0
    /// Ligado, cada busca lê os dados e só responde em `releaseFetch()`: simula uma resposta atrasada.
    var holdsFetches = false
    private var heldFetches: [CheckedContinuation<Void, Never>] = []
    var heldFetchCount: Int { heldFetches.count }

    func fetchAccount() async throws -> Account {
        try await respond(with: account)
    }

    func fetchAccounts() async throws -> [Account] {
        try await respond(with: [account])
    }

    func fetchTransactions() async throws -> [Transaction] {
        try await respond(with: transactions)
    }

    func fetchCards() async throws -> [PaymentCard] {
        try await respond(with: cards)
    }

    /// Responde a busca presa há mais tempo.
    func releaseFetch() {
        heldFetches.removeFirst().resume()
    }

    private func respond<Value>(with value: Value) async throws -> Value {
        let error = error
        if holdsFetches { await withCheckedContinuation { heldFetches.append($0) } }
        if let error { throw error }
        return value
    }

    func findRecipient(key: PixKey) async throws -> PixRecipient {
        if let error { throw error }
        return PixRecipient(name: "Teste", institution: "Banco Teste", key: key)
    }

    func sendPix(to recipient: PixRecipient, amount: Decimal) async throws -> Transaction {
        if let error { throw error }
        sentPixCount += 1
        return Transaction(id: UUID(), title: recipient.name, category: .other, amount: amount, kind: .expense, date: Date())
    }

    func setCard(id: UUID, isBlocked: Bool) async throws -> PaymentCard {
        setCardCount += 1
        try await Task.sleep(for: setCardDelay)
        if let error { throw error }
        guard let index = cards.firstIndex(where: { $0.id == id }) else { throw BankError.cardNotFound }
        cards[index].isBlocked = isBlocked
        return cards[index]
    }

    nonisolated func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }
}
