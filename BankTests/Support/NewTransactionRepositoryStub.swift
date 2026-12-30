import BankCore
import Foundation
@testable import Bank

/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class NewTransactionRepositoryStub: NewTransactionRepository {
    static let bank = TransactionSource(id: UUID(), kind: .account, institution: "Banco Aurora")
    static let card = TransactionSource(id: UUID(), kind: .card, institution: "Banco Aurora")

    var error: Error?
    var categoryIDsByPlace: [String: String] = [:]
    var delay: Duration = .zero
    private(set) var added: [NewTransaction] = []
    /// Com as que falharam.
    private(set) var attempts: [NewTransaction] = []

    func fetchNewTransactionOptions() async throws -> NewTransactionOptions {
        try await respond()
        return NewTransactionOptions(
            categories: TransactionCategory.defaults,
            sources: [.cash, Self.bank, Self.card],
            categoryIDsByPlace: categoryIDsByPlace
        )
    }

    func addTransaction(_ new: NewTransaction) async throws {
        attempts.append(new)
        try await respond()
        added.append(new)
    }

    private func respond() async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
