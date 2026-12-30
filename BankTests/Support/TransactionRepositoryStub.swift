import BankCore
import Foundation
@testable import Bank

/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class TransactionRepositoryStub: TransactionRepository {
    var error: Error?
    var detail: TransactionDetail
    var delay: Duration = .zero
    private(set) var edits: [TransactionEdit] = []
    private(set) var deletions: [UUID] = []

    init(detail: TransactionDetail) {
        self.detail = detail
    }

    func fetchTransactionDetail(id: UUID) async throws -> TransactionDetail {
        try await respond()
        return detail
    }

    func updateTransaction(id: UUID, with edit: TransactionEdit) async throws {
        try await respond()
        edits.append(edit)
    }

    func deleteTransaction(id: UUID) async throws {
        try await respond()
        deletions.append(id)
    }

    private func respond() async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
