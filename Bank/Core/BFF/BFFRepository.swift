import BankCore
import BankNetwork
import Foundation

/// Os dados das telas, lidos e gravados no Bank-BFF. Nada fica guardado no aparelho.
final class BFFRepository: Sendable {
    private let client: BankClient
    private let broadcaster = ChangeBroadcaster()

    init(client: BankClient) {
        self.client = client
    }

    func changes() -> AsyncStream<Void> { broadcaster.stream() }

    /// Avisa mesmo quando falha: se a conexão caiu no meio, a mudança pode ter sido gravada, e as telas leem de novo.
    private func change(_ action: () async throws -> Void) async throws {
        defer { broadcaster.send() }
        try await action()
    }

    /// Troca o "já existe" do servidor pelo erro que a tela mostra embaixo do nome.
    ///
    /// - Parameter wasSaved: ao criar, o servidor também recusa um `id` que já foi salvo com outros dados, quando a resposta da
    ///   primeira vez se perdeu. Aí o nome não é o problema, e quem explica é a mensagem dele. Na dúvida, também.
    private func change(
        orDuplicate error: BankError, wasSaved: () async throws -> Bool = { false }, _ action: () async throws -> Void
    ) async throws {
        do {
            try await change(action)
        } catch let refusal as FetchError {
            guard case .refused(status: 409, _) = refusal, (try? await wasSaved()) == false else { throw refusal }
            throw error
        }
    }
}

extension BFFRepository: StatementRepository {
    func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement {
        try MonthStatement(try await client.statement(month: BFF.text(for: month)))
    }

    func searchTransactions(_ text: String) async throws -> StatementSearch {
        try StatementSearch(try await client.search(String(text.prefix(StatementSearch.maximumTextLength))))
    }
}

extension BFFRepository: HomeRepository {
    func fetchHome() async throws -> MonthOverview { try MonthOverview(try await client.home()) }
}

extension BFFRepository: BanksRepository {
    func fetchBanks() async throws -> ConnectedBanks { try ConnectedBanks(try await client.banks()) }
}

extension BFFRepository: YearRepository {
    func fetchYear() async throws -> YearOverview { try YearOverview(try await client.year()) }
}

extension BFFRepository: BudgetRepository {
    func fetchBudget() async throws -> MonthBudget { try MonthBudget(try await client.budget()) }

    func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail {
        try CategoryBudgetDetail(try await client.budget(categoryID: id))
    }
}

extension BFFRepository: TransactionRepository {
    func fetchTransactionDetail(id: UUID) async throws -> TransactionDetail {
        try TransactionDetail(try await client.transaction(id: id))
    }

    func updateTransaction(id: UUID, with edit: TransactionEdit) async throws {
        try await change { try await client.updateTransaction(id: id, BFF.TransactionChoices(edit)) }
    }

    func deleteTransaction(id: UUID) async throws {
        try await change { try await client.deleteTransaction(id: id) }
    }
}

extension BFFRepository: NewTransactionRepository {
    func fetchNewTransactionOptions() async throws -> NewTransactionOptions {
        NewTransactionOptions(try await client.entryOptions())
    }

    func addTransaction(_ new: NewTransaction) async throws {
        let fields = try BFF.TransactionFields(new)
        try await change { try await client.addTransaction(id: new.id, fields) }
    }
}

extension BFFRepository: CategoryRepository {
    func fetchCategories() async throws -> [TransactionCategory] {
        try await client.categories().categories.map { TransactionCategory($0) }
    }

    func addCategory(_ category: TransactionCategory) async throws {
        // Só as que já vêm prontas no servidor têm um `id` que não é um UUID.
        guard let id = UUID(uuidString: category.id) else { throw BankError.duplicateCategoryName }
        let fields = try BFF.CategoryFields(category)
        try await change(orDuplicate: .duplicateCategoryName) {
            try await client.categories().categories.contains { UUID(uuidString: $0.id) == id }
        } _: {
            try await client.addCategory(id: id, fields)
        }
    }

    func updateCategory(_ category: TransactionCategory) async throws {
        let fields = try BFF.CategoryFields(category)
        try await change(orDuplicate: .duplicateCategoryName) { try await client.updateCategory(id: category.id, fields) }
    }

    func fetchDeletion(ofCategory id: String) async throws -> CategoryDeletion {
        let items = try await client.categories().categories
        guard let item = items.first(where: { $0.id == id }) else { throw BankError.categoryNotFound }
        return CategoryDeletion(
            transactionCount: item.transactionCount,
            destinations: items.filter { $0.id != id }.map { TransactionCategory($0) }
        )
    }

    func deleteCategory(id: String, movingTransactionsTo destinationID: String) async throws {
        try await change { try await client.deleteCategory(id: id, movingTo: destinationID) }
    }
}

extension BFFRepository: BillRepository {
    func fetchBillsOverview() async throws -> BillsOverview { try BillsOverview(try await client.recurringBills()) }

    func addBill(_ bill: RecurringBill) async throws {
        let fields = try BFF.RecurringBillFields(bill)
        try await change(orDuplicate: .duplicateBillName) {
            let saved = try await client.recurringBills()
            return (saved.pending + saved.paid).contains { $0.id == bill.id }
        } _: {
            try await client.addRecurringBill(id: bill.id, fields)
        }
    }

    func updateBill(_ bill: RecurringBill) async throws {
        let fields = try BFF.RecurringBillFields(bill)
        try await change(orDuplicate: .duplicateBillName) { try await client.updateRecurringBill(id: bill.id, fields) }
    }

    func deleteBill(id: UUID) async throws {
        try await change { try await client.deleteRecurringBill(id: id) }
    }

    func setBill(id: UUID, isPaid: Bool) async throws {
        try await change { try await client.setRecurringBill(id: id, isPaid: isPaid) }
    }

    func dismissBillSuggestion(name: String) async throws {
        try await change { try await client.dismissSuggestion(name: name) }
    }
}
