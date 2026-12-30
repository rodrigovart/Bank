import BankCore
import Foundation
@testable import Bank

/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class BillRepositoryStub: BillRepository {
    var error: Error?
    var bills: [RecurringBill] = []
    var suggestion: BillSuggestion?
    var delay: Duration = .zero
    private(set) var added: [RecurringBill] = []
    private(set) var updated: [RecurringBill] = []
    private(set) var deletions: [UUID] = []
    private(set) var payments: [Bool] = []
    private(set) var dismissedNames: [String] = []

    func fetchBillsOverview() async throws -> BillsOverview {
        try await respond()
        let month = CalendarMonth(containing: Date())
        return BillsOverview(bills: MonthBills(bills: bills, transactions: [], month: month), suggestion: suggestion)
    }

    func addBill(_ bill: RecurringBill) async throws {
        try await respond()
        added.append(bill)
    }

    func updateBill(_ bill: RecurringBill) async throws {
        try await respond()
        updated.append(bill)
    }

    func deleteBill(id: UUID) async throws {
        try await respond()
        deletions.append(id)
    }

    func setBill(id: UUID, isPaid: Bool) async throws {
        try await respond()
        payments.append(isPaid)
    }

    func dismissBillSuggestion(name: String) async throws {
        try await respond()
        dismissedNames.append(name)
    }

    nonisolated func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }

    private func respond() async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
