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
    /// Ligado, cada busca lê os dados e só responde em `releaseFetch()`: simula uma resposta atrasada.
    @MainActor var holdsFetches = false
    @MainActor private var heldFetches: [CheckedContinuation<Void, Never>] = []
    @MainActor var heldFetchCount: Int { heldFetches.count }

    @MainActor
    func fetchAccount() async throws -> Account {
        try await respond(with: account)
    }

    @MainActor
    func fetchTransactions() async throws -> [Transaction] {
        try await respond(with: transactions)
    }

    @MainActor
    func fetchCards() async throws -> [BankCard] {
        try await respond(with: cards)
    }

    /// Responde a busca presa há mais tempo.
    @MainActor
    func releaseFetch() {
        heldFetches.removeFirst().resume()
    }

    @MainActor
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
