import BankCore
import Foundation
@testable import Bank

/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class CategoryRepositoryStub: CategoryRepository {
    var error: Error?
    var categories = TransactionCategory.defaults
    var transactionCount = 0
    var delay: Duration = .zero
    private(set) var added: [TransactionCategory] = []
    private(set) var updated: [TransactionCategory] = []
    private(set) var deletions: [[String]] = []

    func fetchCategories() async throws -> [TransactionCategory] {
        try await respond()
        return categories
    }

    func addCategory(_ category: TransactionCategory) async throws {
        try await respond()
        added.append(category)
    }

    func updateCategory(_ category: TransactionCategory) async throws {
        try await respond()
        updated.append(category)
    }

    func fetchDeletion(ofCategory id: String) async throws -> CategoryDeletion {
        try await respond()
        return CategoryDeletion(transactionCount: transactionCount, destinations: categories.filter { $0.id != id })
    }

    func deleteCategory(id: String, movingTransactionsTo destinationID: String) async throws {
        try await respond()
        deletions.append([id, destinationID])
    }

    nonisolated func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }

    private func respond() async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
