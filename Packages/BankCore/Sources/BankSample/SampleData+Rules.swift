import BankCore
import Foundation

/// O que cada mudança faz nos dados de exemplo. Nenhuma destas funções espera: ou muda tudo, ou falha.
extension SampleData {
    var monthBills: MonthBills {
        MonthBills(bills: bills, transactions: transactions, month: CalendarMonth(containing: Date()))
    }

    var budgetDetails: [CategoryBudgetDetail] {
        CategoryBudgetDetail.all(categories: categories, transactions: transactions, bills: monthBills)
    }

    // MARK: - Categorias

    func categoryIndex(_ id: String) throws -> Int {
        guard let index = categories.firstIndex(where: { $0.id == id }) else { throw BankError.categoryNotFound }
        return index
    }

    func validated(_ category: TransactionCategory) throws -> TransactionCategory {
        var category = category
        category.name = try TransactionCategory.validName(category.name)
        if let limit = category.monthlyLimit, limit.cents <= 0 { category.monthlyLimit = nil }
        if categories.contains(where: { $0.id != category.id && $0.hasSameName(as: category) }) {
            throw BankError.duplicateCategoryName
        }
        return category
    }

    mutating func replaceCategory(_ id: String, with category: TransactionCategory) {
        for index in transactions.indices where transactions[index].category.id == id { transactions[index].category = category }
        for index in bills.indices where bills[index].category.id == id { bills[index].category = category }
        categoryIDsByPlace = categoryIDsByPlace.mapValues { $0 == id ? category.id : $0 }
        if let suggestion, suggestion.bill.category.id == id {
            var bill = suggestion.bill
            bill.category = category
            self.suggestion = BillSuggestion(monthCount: suggestion.monthCount, bill: bill)
        }
    }

    // MARK: - Lançamentos

    func transactionIndex(_ id: UUID) throws -> Int {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { throw BankError.transactionNotFound }
        return index
    }

    mutating func add(_ new: NewTransaction) throws {
        // Repetir o pedido depois de uma falha não grava duas vezes.
        guard !transactions.contains(where: { $0.id == new.id }) else { return }
        guard new.amount.cents > 0 else { throw BankError.invalidAmount }
        guard new.date <= Date() else { throw BankError.futureTransaction }
        let title = try NewTransaction.validTitle(new.title)
        guard let source = Self.sources.first(where: { $0.id == new.sourceID }) else { throw BankError.sourceNotFound }
        guard source.accepts(new.kind) else { throw BankError.incomeOnCard }
        let category = new.kind == .income ? .other : categories[try categoryIndex(new.categoryID)]
        insert(Transaction(
            id: new.id, title: title, category: category, amount: new.amount, kind: new.kind, date: new.date, source: source,
            isManual: true
        ))
        // Se a conta já existe, este é só mais um pagamento.
        if new.repeatsMonthly, new.kind == .expense, !hasBill(named: title) {
            try add(RecurringBill(
                id: UUID(), name: title, amount: new.amount, amountVaries: false,
                dueDay: Calendar.current.component(.day, from: new.date), category: category, source: source
            ))
        }
        linkPayments()
    }

    private mutating func insert(_ transaction: Transaction) {
        let index = transactions.firstIndex { $0.date <= transaction.date } ?? transactions.endIndex
        transactions.insert(transaction, at: index)
    }

    // MARK: - Contas fixas

    func billIndex(_ id: UUID) throws -> Int {
        guard let index = bills.firstIndex(where: { $0.id == id }) else { throw BankError.billNotFound }
        return index
    }

    func validated(_ bill: RecurringBill) throws -> RecurringBill {
        var bill = bill
        bill.name = try RecurringBill.validName(bill.name)
        guard bill.amount.cents > 0 else { throw BankError.invalidAmount }
        guard (1...31).contains(bill.dueDay) else { throw BankError.invalidDueDay }
        guard let source = bill.source, Self.sources.contains(source) else { throw BankError.sourceNotFound }
        bill.category = categories[try categoryIndex(bill.category.id)]
        if hasBill(named: bill.name, except: bill.id) { throw BankError.duplicateBillName }
        return bill
    }

    mutating func add(_ bill: RecurringBill) throws {
        bills.append(try validated(bill))
        closeSuggestion(named: bill.name)
        linkPayments()
    }

    mutating func closeSuggestion(named name: String) {
        guard let bill = suggestion?.bill, TransactionPlace.key(for: bill.name) == TransactionPlace.key(for: name) else { return }
        suggestion = nil
    }

    /// O gasto deste mês com o nome da conta é o pagamento dela.
    mutating func linkPayments() {
        for bill in monthBills.pending.map(\.bill) {
            linkExpense(to: bill) { TransactionPlace.key(for: $0.title) == TransactionPlace.key(for: bill.name) }
        }
    }

    /// Se o Extrato já tem um gasto de mesmo valor e origem, é ele o pagamento. Se não tem, lança um.
    mutating func pay(_ bill: RecurringBill) {
        if linkExpense(to: bill, where: { $0.countsInTotals && $0.amount == bill.amount && $0.source == bill.source }) { return }
        let entry = Transaction(
            id: UUID(), title: bill.name, category: bill.category, amount: bill.amount, kind: .expense, date: Date(),
            source: bill.source, isManual: true, billID: bill.id
        )
        billEntries.insert(entry.id)
        insert(entry)
    }

    mutating func undoPayment(of bill: RecurringBill) throws {
        if removeEntries(of: bill.id) { return }
        let month = monthBills.month
        for index in transactions.indices where transactions[index].billID == bill.id && month.contains(transactions[index].date) {
            // Desligar não adiantaria: o nome igual ligaria os dois de novo.
            if TransactionPlace.key(for: transactions[index].title) == TransactionPlace.key(for: bill.name) {
                throw BankError.billPaidByName
            }
            transactions[index].billID = nil
        }
    }

    /// Apaga o que o app lançou para esta conta. - Returns: se havia algum.
    mutating func removeEntries(of billID: UUID) -> Bool {
        let count = transactions.count
        let entries = billEntries
        transactions.removeAll { $0.billID == billID && entries.contains($0.id) }
        return transactions.count < count
    }

    @discardableResult
    private mutating func linkExpense(to bill: RecurringBill, where matches: (Transaction) -> Bool) -> Bool {
        let month = monthBills.month
        // O mais antigo do mês.
        guard let index = transactions.lastIndex(where: {
            $0.kind == .expense && $0.billID == nil && month.contains($0.date) && matches($0)
        }) else { return false }
        transactions[index].billID = bill.id
        return true
    }

    private func hasBill(named name: String, except id: UUID? = nil) -> Bool {
        let key = TransactionPlace.key(for: name)
        return bills.contains { $0.id != id && TransactionPlace.key(for: $0.name) == key }
    }
}
