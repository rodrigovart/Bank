import BankCore
import Foundation

/// O app sem servidor: responde a todas as telas com `SampleData`. O que a pessoa muda some quando o app fecha.
///
/// Cumpre os mesmos contratos do `BFFRepository`, mas quem aplica as regras de verdade é o servidor. Aqui há só o que
/// as telas deixam fazer.
public actor SampleRepository {
    private var data = SampleData()
    private let latency: Duration
    private nonisolated let broadcaster = ChangeBroadcaster()

    /// - Parameter latency: atraso artificial, para mostrar os estados de carregamento.
    public init(latency: Duration = .zero) {
        self.latency = latency
        data.linkPayments()
    }

    public nonisolated func changes() -> AsyncStream<Void> {
        broadcaster.stream()
    }

    private func read() async throws -> SampleData {
        if latency > .zero { try await Task.sleep(for: latency) }
        return data
    }

    /// Uma falha no meio não muda nada. E não há `await` entre conferir e gravar: dois toques não gravam duas vezes.
    private func change(_ body: (inout SampleData) throws -> Void) async throws {
        if latency > .zero { try await Task.sleep(for: latency) }
        var changed = data
        try body(&changed)
        data = changed
        broadcaster.send()
    }
}

// MARK: - Mês, Extrato, Bancos e ano

extension SampleRepository: HomeRepository, StatementRepository, BanksRepository, YearRepository {
    public func fetchHome() async throws -> MonthOverview {
        let month = CalendarMonth(containing: Date())
        let banks = SampleData.banks()
        return MonthOverview(
            month: month,
            summary: StatementSummary(transactions: try await read().transactions, month: month),
            banks: BanksOverview(
                total: banks.total, accounts: banks.banks.flatMap(\.accounts),
                invoices: banks.banks.flatMap(\.cards).compactMap(\.invoice)
            )
        )
    }

    public func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement {
        MonthStatement(month: month, transactions: try await read().transactions, now: Date())
    }

    public func searchTransactions(_ text: String) async throws -> StatementSearch {
        StatementSearch(text, in: try await read().transactions)
    }

    public func fetchBanks() async throws -> ConnectedBanks {
        _ = try await read()
        return SampleData.banks()
    }

    public func fetchYear() async throws -> YearOverview {
        YearOverview(transactions: try await read().transactions)
    }
}

// MARK: - Orçamento

extension SampleRepository: BudgetRepository {
    public func fetchBudget() async throws -> MonthBudget {
        MonthBudget(categories: try await read().budgetDetails, now: Date())
    }

    public func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail {
        guard let detail = try await read().budgetDetails.first(where: { $0.line.id == id }) else { throw BankError.categoryNotFound }
        return detail
    }
}

// MARK: - Categorias

extension SampleRepository: CategoryRepository {
    public func fetchCategories() async throws -> [TransactionCategory] {
        try await read().categories
    }

    public func addCategory(_ category: TransactionCategory) async throws {
        try await change { $0.categories.append(try $0.validated(category)) }
    }

    public func updateCategory(_ category: TransactionCategory) async throws {
        try await change { data in
            let index = try data.categoryIndex(category.id)
            data.categories[index] = try data.validated(category)
            data.replaceCategory(category.id, with: data.categories[index])
        }
    }

    public func fetchDeletion(ofCategory id: String) async throws -> CategoryDeletion {
        let data = try await read()
        return CategoryDeletion(
            transactionCount: data.transactions.filter { $0.category.id == id }.count,
            destinations: data.categories.filter { $0.id != id }
        )
    }

    public func deleteCategory(id: String, movingTransactionsTo destinationID: String) async throws {
        try await change { data in
            guard id != TransactionCategory.other.id else { throw BankError.requiredCategory }
            guard id != destinationID else { throw BankError.categoryNotFound }
            let destination = data.categories[try data.categoryIndex(destinationID)]
            data.categories.remove(at: try data.categoryIndex(id))
            data.replaceCategory(id, with: destination)
        }
    }
}

// MARK: - Lançamentos

extension SampleRepository: TransactionRepository, NewTransactionRepository {
    public func fetchTransactionDetail(id: UUID) async throws -> TransactionDetail {
        let data = try await read()
        let transaction = data.transactions[try data.transactionIndex(id)]
        return TransactionDetail(
            transaction: transaction, categories: data.categories,
            placeCategoryID: data.categoryIDsByPlace[TransactionPlace.key(for: transaction.title)]
        )
    }

    public func updateTransaction(id: UUID, with edit: TransactionEdit) async throws {
        try await change { data in
            let index = try data.transactionIndex(id)
            var transaction = data.transactions[index]
            transaction.category = data.categories[try data.categoryIndex(edit.categoryID)]
            // Igual à regra não é uma escolha: a transação continua acompanhando o `purpose`.
            transaction.countsInTotalsChoice = edit.countsInTotals == transaction.purpose.countsInTotals ? nil : edit.countsInTotals
            data.transactions[index] = transaction
            let place = TransactionPlace.key(for: transaction.title)
            switch edit.placeRule {
            case .keep: break
            case .set: data.categoryIDsByPlace[place] = edit.categoryID
            case .remove: data.categoryIDsByPlace[place] = nil
            }
        }
    }

    public func deleteTransaction(id: UUID) async throws {
        try await change { data in
            let index = try data.transactionIndex(id)
            guard data.transactions[index].isManual else { throw BankError.requiredTransaction }
            data.transactions.remove(at: index)
            data.linkPayments()
        }
    }

    public func fetchNewTransactionOptions() async throws -> NewTransactionOptions {
        let data = try await read()
        return NewTransactionOptions(
            categories: data.categories, sources: SampleData.sources, categoryIDsByPlace: data.categoryIDsByPlace
        )
    }

    public func addTransaction(_ new: NewTransaction) async throws {
        try await change { try $0.add(new) }
    }
}

// MARK: - Contas fixas

extension SampleRepository: BillRepository {
    public func fetchBillsOverview() async throws -> BillsOverview {
        let data = try await read()
        return BillsOverview(bills: data.monthBills, suggestion: data.suggestion)
    }

    public func addBill(_ bill: RecurringBill) async throws {
        try await change { try $0.add(bill) }
    }

    public func updateBill(_ bill: RecurringBill) async throws {
        try await change { data in
            let index = try data.billIndex(bill.id)
            data.bills[index] = try data.validated(bill)
            // O que o app lançou neste mês acompanha a conta.
            if data.removeEntries(of: bill.id) { data.pay(data.bills[index]) }
            data.linkPayments()
        }
    }

    public func deleteBill(id: UUID) async throws {
        try await change { data in
            data.bills.remove(at: try data.billIndex(id))
            for index in data.transactions.indices where data.transactions[index].billID == id {
                data.transactions[index].billID = nil
            }
        }
    }

    public func setBill(id: UUID, isPaid: Bool) async throws {
        try await change { data in
            let bill = data.bills[try data.billIndex(id)]
            guard isPaid != data.monthBills.paid.contains(where: { $0.id == id }) else { return }
            if isPaid { data.pay(bill) } else { try data.undoPayment(of: bill) }
        }
    }

    public func dismissBillSuggestion(name: String) async throws {
        try await change { $0.closeSuggestion(named: name) }
    }
}
