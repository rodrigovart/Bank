import BankCore
import Foundation

/// No `MainActor`, como os testes: duas chamadas simultâneas não disputam os dados.
@MainActor
final class BillRepositoryStub: BillRepository {
    var error: Error?
    var bills: [RecurringBill] = []
    var suggestion: BillSuggestion?
    var delay: Duration = .zero
    private var paidIDs: Set<UUID> = []
    private nonisolated let broadcaster = ChangeBroadcaster()
    private(set) var added: [RecurringBill] = []
    private(set) var updated: [RecurringBill] = []
    private(set) var deletions: [UUID] = []
    private(set) var payments: [Bool] = []
    private(set) var dismissedNames: [String] = []

    func fetchBillsOverview() async throws -> BillsOverview {
        try await respond()
        let month = CalendarMonth(containing: Date())
        let items = bills.map { bill in
            MonthBill(
                bill: bill, dueDate: month.date(ofDay: bill.dueDay),
                payment: paidIDs.contains(bill.id) ? BillPayment(date: Date(), amount: bill.amount) : nil
            )
        }
        return BillsOverview(
            bills: MonthBills(month: month, pending: items.filter { !$0.isPaid }, paid: items.filter(\.isPaid)),
            suggestion: suggestion
        )
    }

    func addBill(_ bill: RecurringBill) async throws {
        try await respond()
        added.append(bill)
        bills.append(bill)
        if suggestion?.bill.id == bill.id { suggestion = nil }
        broadcaster.send()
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
        if isPaid { paidIDs.insert(id) } else { paidIDs.remove(id) }
        broadcaster.send()
    }

    func dismissBillSuggestion(name: String) async throws {
        try await respond()
        dismissedNames.append(name)
    }

    nonisolated func changes() -> AsyncStream<Void> {
        broadcaster.stream()
    }

    private func respond() async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
