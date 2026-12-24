import Foundation
@testable import Bank

/// Repositório controlado pelo teste: devolve o que for configurado ou falha.
final class BankRepositoryStub: BankRepository, @unchecked Sendable {
    var error: Error?
    var account = Account(id: UUID(), holderName: "Teste", agency: "0001", number: "1-0", balance: 100, creditLimit: 0)
    var transactions: [Transaction] = []
    var cards: [BankCard] = []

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

    func sendPix(key: String, amount: Decimal) async throws -> Transaction {
        if let error { throw error }
        return Transaction(id: UUID(), title: key, category: "Pix", amount: amount, kind: .expense, date: Date())
    }

    func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }
}
