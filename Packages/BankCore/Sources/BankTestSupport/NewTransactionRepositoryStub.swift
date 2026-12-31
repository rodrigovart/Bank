import BankCore
import Foundation

/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
public final class NewTransactionRepositoryStub: NewTransactionRepository {
    public static let bank = TransactionSource(id: UUID(), kind: .account, institution: "Banco Aurora")
    public static let card = TransactionSource(id: UUID(), kind: .card, institution: "Banco Aurora")

    public var error: Error?
    public var categoryIDsByPlace: [String: String] = [:]
    public var delay: Duration = .zero
    public private(set) var added: [NewTransaction] = []
    /// Com as que falharam.
    public private(set) var attempts: [NewTransaction] = []

    public init() {}

    public func fetchNewTransactionOptions() async throws -> NewTransactionOptions {
        try await respond()
        return NewTransactionOptions(
            categories: TransactionCategory.defaults,
            sources: [.cash, Self.bank, Self.card],
            categoryIDsByPlace: categoryIDsByPlace
        )
    }

    public func addTransaction(_ new: NewTransaction) async throws {
        attempts.append(new)
        try await respond()
        added.append(new)
    }

    private func respond() async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
