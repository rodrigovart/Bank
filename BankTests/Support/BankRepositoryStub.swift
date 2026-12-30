import Foundation
@testable import Bank

/// Repositório controlado pelo teste: devolve o que for configurado ou falha.
/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class BankRepositoryStub: BankRepository {
    var error: Error?
    var account = Account(id: UUID(), institution: "Teste", holderName: "Teste", agency: "0001", number: "1-0", balance: 100, creditLimit: 0)
    var transactions: [Transaction] = []
    var cards: [PaymentCard] = []
    /// Ligado, cada busca lê os dados e só responde em `releaseFetch()`: simula uma resposta atrasada.
    var holdsFetches = false
    private var heldFetches: [CheckedContinuation<Void, Never>] = []
    var heldFetchCount: Int { heldFetches.count }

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

    nonisolated func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }
}
