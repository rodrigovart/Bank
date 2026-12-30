import Foundation
import SwiftData

/// As contas fixas e o reconhecimento de quem as pagou.
extension SwiftDataBankRepository {
    func fetchBillsOverview() async throws -> BillsOverview {
        async let bills = fetchBills()
        async let transactions = fetchTransactions()
        async let suggestion = fetchBillSuggestion()
        return try await BillsOverview(
            bills: MonthBills(bills: bills, transactions: transactions, month: currentMonth), suggestion: suggestion
        )
    }

    func fetchBills() async throws -> [RecurringBill] {
        try await simulateLatency()
        let categories = try categoriesByID()
        let sources = try sourcesByID()
        let fallback = categories[TransactionCategory.other.id] ?? .other
        return try billRecords().map { record in
            record.model(source: record.sourceID.flatMap { sources[$0] }, category: categories[record.categoryID] ?? fallback)
        }
    }

    func addBill(_ bill: RecurringBill) async throws {
        try await simulateLatency()
        let bill = try validated(bill)
        try commit { try insert(bill) }
    }

    func updateBill(_ bill: RecurringBill) async throws {
        try await simulateLatency()
        let bill = try validated(bill)
        let record = try billRecord(id: bill.id)
        try commit {
            record.update(with: bill)
            // O que o app lançou neste mês acompanha a conta. O que veio do banco não muda.
            if let placeholder = try payments(of: bill.id, in: currentMonth).first(where: \.isBillPlaceholder) {
                placeholder.title = bill.name
                placeholder.amountInCents = bill.amount.cents
                placeholder.category = bill.category.id
                placeholder.sourceID = bill.source?.id
                try recognizePurposes(from: placeholder.date, to: placeholder.date)
            }
            try linkBillPayments(on: [Date()])
        }
    }

    func deleteBill(id: UUID) async throws {
        try await simulateLatency()
        let record = try billRecord(id: id)
        try commit {
            let billID: UUID? = id
            for payment in try modelContext.fetch(FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.billID == billID })) {
                payment.billID = nil
                payment.isBillPlaceholder = false
            }
            // Quem apaga já respondeu: sem isto, o app perguntaria em seguida se ela é uma conta fixa.
            modelContext.insert(DismissedBillRecord(place: record.place))
            modelContext.delete(record)
        }
    }

    func setBill(id: UUID, isPaid: Bool) async throws {
        try await simulateLatency()
        let bill = try billRecord(id: id)
        let payments = try payments(of: id, in: currentMonth)
        guard isPaid == payments.isEmpty else { return }
        try commit {
            if isPaid { try pay(bill) } else { try undo(payments, of: bill) }
        }
    }

    func fetchBillSuggestion() async throws -> BillSuggestion? {
        try await simulateLatency()
        try seedIfNeeded()
        let now = Date()
        let dismissed = try modelContext.fetch(FetchDescriptor<DismissedBillRecord>()).map(\.place)
        let known = try billRecords().map(\.place)
        // Um ano basta para reconhecer uma repetição, e a leitura não cresce com o histórico.
        let start = Calendar.current.date(byAdding: .year, value: -1, to: now) ?? now
        return BillSuggester(now: now).suggestion(from: try transactions(since: start), ignoredPlaces: Set(dismissed + known))
    }

    func dismissBillSuggestion(name: String) async throws {
        try await simulateLatency()
        try commit { modelContext.insert(DismissedBillRecord(place: TransactionPlace.key(for: name))) }
    }

    // MARK: - Pagamento

    /// Liga cada conta fixa ao gasto que a pagou, nos meses destas datas. Repetir não muda nada.
    ///
    /// O nome igual basta, mesmo no que está fora das somas, como uma fatura cadastrada como conta fixa.
    /// O que a pessoa marcou à mão dá lugar ao lançamento de verdade: contar os dois dobraria o gasto.
    /// Não grava: quem chama grava tudo de uma vez.
    func linkBillPayments(on dates: [Date]) throws {
        let bills = try billRecords()
        guard !bills.isEmpty else { return }
        // Do mais antigo para o mais novo: a previsão de uma conta que varia fica com o último pagamento.
        for month in Set(dates.map { CalendarMonth(containing: $0) }).sorted() {
            let expenses = try expenses(in: month)
            let byPlace = Dictionary(grouping: expenses) { TransactionPlace.key(for: $0.title) }
            for bill in bills { try link(bill, expenses: expenses, named: byPlace[bill.place] ?? []) }
        }
    }

    private func link(_ bill: BillRecord, expenses: [TransactionRecord], named: [TransactionRecord]) throws {
        let linked = expenses.filter { $0.billID == bill.id }
        let placeholder = linked.first(where: \.isBillPlaceholder)
        // Em passos, e não com `??`: o Swift do CI recusa os registros dentro de closures aninhadas do actor.
        var payment = linked.first { !$0.isBillPlaceholder }
        if payment == nil { payment = named.first { $0.billID == nil } }
        if payment == nil, let placeholder {
            let (amount, source) = (placeholder.amountInCents, placeholder.sourceID)
            payment = expenses.first { $0.couldPayBill(amountInCents: amount, sourceID: source) }
        }
        guard let payment else { return }
        // Quando o banco muda a data, dois pagamentos podem cair no mesmo mês.
        for other in linked where other !== payment && other !== placeholder { other.billID = nil }
        if let placeholder { modelContext.delete(placeholder) }
        if payment.billID == nil { try setPayment(payment, of: bill) }
    }

    private func setPayment(_ payment: TransactionRecord, of bill: BillRecord) throws {
        payment.billID = bill.id
        guard bill.amountVaries else { return }
        let billID: UUID? = bill.id
        let date = payment.date
        let newer = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.billID == billID && $0.date > date })
        if try modelContext.fetchCount(newer) == 0 { bill.amountInCents = payment.amountInCents }
    }

    private func pay(_ bill: BillRecord) throws {
        // O banco pode usar outro nome, como "DEB AUT 0231" para a internet.
        let (amount, sourceID) = (bill.amountInCents, bill.sourceID)
        let expenses = try expenses(in: currentMonth)
        if let payment = expenses.first(where: { $0.couldPayBill(amountInCents: amount, sourceID: sourceID) }) {
            return try setPayment(payment, of: bill)
        }
        let now = Date()
        let source = try bill.sourceID.flatMap { try sourcesByID()[$0] }
        let category = try categoriesByID()[bill.categoryID] ?? .other
        let record = TransactionRecord(Transaction(
            id: UUID(), title: bill.name, category: category, amount: Decimal(cents: bill.amountInCents), kind: .expense,
            date: now, source: source, isManual: true, billID: bill.id
        ))
        // Uma conta que saiu do app continua anotada, para o gasto não parecer da principal.
        record.sourceID = bill.sourceID
        record.isBillPlaceholder = true
        modelContext.insert(record)
        try recognizePurposes(from: now, to: now)
    }

    private func undo(_ payments: [TransactionRecord], of bill: BillRecord) throws {
        for payment in payments {
            if payment.isBillPlaceholder {
                let date = payment.date
                modelContext.delete(payment)
                try recognizePurposes(from: date, to: date)
            } else if TransactionPlace.key(for: payment.title) == bill.place {
                // Desligar não adiantaria: a próxima leitura do banco ligaria de novo.
                throw BankError.billPaidByName
            } else {
                payment.billID = nil
            }
        }
    }

    // MARK: - Apoio

    private var currentMonth: CalendarMonth { CalendarMonth(containing: Date()) }

    /// Do mais antigo para o mais novo.
    private func expenses(in month: CalendarMonth) throws -> [TransactionRecord] {
        let (start, end, kind) = (month.start, month.end, TransactionKind.expense.rawValue)
        return try modelContext.fetch(FetchDescriptor<TransactionRecord>(
            predicate: #Predicate { $0.date >= start && $0.date < end && $0.kindRawValue == kind },
            sortBy: [SortDescriptor(\.date)]
        ))
    }

    private func payments(of id: UUID, in month: CalendarMonth) throws -> [TransactionRecord] {
        try expenses(in: month).filter { $0.billID == id }
    }

    /// Um lançamento que "repete todo mês" cria a conta. Se ela já existe, ele é só mais um pagamento.
    func addBillIfNew(paidBy transaction: Transaction, from source: TransactionSource) throws {
        let place = TransactionPlace.key(for: transaction.title)
        guard try !billRecords().contains(where: { $0.place == place }) else { return }
        try insert(RecurringBill(
            id: UUID(), name: transaction.title, amount: transaction.amount, amountVaries: false,
            dueDay: Calendar.current.component(.day, from: transaction.date), category: transaction.category, source: source
        ))
    }

    /// Para um lançamento do banco entrar na categoria que a pessoa deu à conta fixa.
    func billCategoryIDsByPlace() throws -> [String: String] {
        Dictionary(try billRecords().map { ($0.place, $0.categoryID) }, uniquingKeysWith: { first, _ in first })
    }

    private func insert(_ bill: RecurringBill) throws {
        let record = BillRecord(bill)
        let place = record.place
        modelContext.insert(record)
        let dismissed = FetchDescriptor<DismissedBillRecord>(predicate: #Predicate { $0.place == place })
        for answer in try modelContext.fetch(dismissed) { modelContext.delete(answer) }
        try linkBillPayments(on: [Date()])
    }

    private func validated(_ bill: RecurringBill) throws -> RecurringBill {
        var bill = bill
        bill.name = try RecurringBill.validName(bill.name)
        guard bill.amount.cents > 0 else { throw BankError.invalidAmount }
        guard (1...31).contains(bill.dueDay) else { throw BankError.invalidDueDay }
        guard try categoriesByID()[bill.category.id] != nil else { throw BankError.categoryNotFound }
        guard let source = bill.source, try sourcesByID()[source.id] != nil else { throw BankError.sourceNotFound }
        let place = TransactionPlace.key(for: bill.name)
        if try billRecords().contains(where: { $0.id != bill.id && $0.place == place }) { throw BankError.duplicateBillName }
        return bill
    }

    private func billRecords() throws -> [BillRecord] {
        try modelContext.fetch(FetchDescriptor<BillRecord>(sortBy: [SortDescriptor(\.dueDay), SortDescriptor(\.name)]))
    }

    private func billRecord(id: UUID) throws -> BillRecord {
        try seedIfNeeded()
        let descriptor = FetchDescriptor<BillRecord>(predicate: #Predicate { $0.id == id })
        guard let record = try modelContext.fetch(descriptor).first else { throw BankError.billNotFound }
        return record
    }
}
