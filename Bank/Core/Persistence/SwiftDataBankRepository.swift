import Foundation
import SwiftData

/// Banco local: guarda tudo com SwiftData e aplica as regras das operações.
/// Por ser um actor, duas transferências nunca leem o mesmo saldo ao mesmo tempo.
actor SwiftDataBankRepository: ModelActor, BankRepository, PixRepository, CardRepository, CategoryRepository,
    TransactionRepository, NewTransactionRepository, BillRepository {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor

    // O que não é `private` aqui serve às extensões deste actor, que ficam em outros arquivos. As telas só veem os protocolos.
    private let latency: Duration
    private nonisolated let broadcaster = ChangeBroadcaster()

    /// - Parameter latency: atraso artificial, para exercitar os estados de carregamento.
    init(modelContainer: ModelContainer, latency: Duration = .zero) {
        self.modelContainer = modelContainer
        self.latency = latency
        modelExecutor = DefaultSerialModelExecutor(modelContext: ModelContext(modelContainer))
    }

    nonisolated func changes() -> AsyncStream<Void> {
        broadcaster.stream()
    }

    func fetchAccount() async throws -> Account {
        try await simulateLatency()
        return try accountRecord().model
    }

    func fetchAccounts() async throws -> [Account] {
        try await simulateLatency()
        try seedIfNeeded()
        return try accountsMainFirst()
    }

    func fetchTransactions() async throws -> [Transaction] {
        try await simulateLatency()
        try seedIfNeeded()
        return try transactions()
    }

    /// Da mais nova para a mais antiga.
    func transactions(since start: Date = .distantPast) throws -> [Transaction] {
        let descriptor = FetchDescriptor<TransactionRecord>(
            predicate: #Predicate { $0.date >= start }, sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        let mainSource = try accountRecord().model.source
        let sources = try sourcesByID()
        let categories = try categoriesByID()
        let fallback = categories[TransactionCategory.other.id] ?? .other
        return try modelContext.fetch(descriptor).map { record in
            // Conta que não existe mais fica sem nome. Só a transação antiga, sem conta gravada, é da principal.
            let source = record.sourceID.map { sources[$0] } ?? mainSource
            return record.model(source: source, category: categories[record.category] ?? fallback)
        }
    }

    func fetchCards() async throws -> [PaymentCard] {
        try await simulateLatency()
        try seedIfNeeded()
        let descriptor = FetchDescriptor<CardRecord>(sortBy: [SortDescriptor(\.typeRawValue)])
        return try modelContext.fetch(descriptor).map(\.model)
    }

    func findRecipient(key: PixKey) async throws -> PixRecipient {
        try await simulateLatency()
        return PixDirectory.recipient(for: key)
    }

    func sendPix(to recipient: PixRecipient, amount: Decimal) async throws -> Transaction {
        try await simulateLatency()

        // Daqui em diante não pode haver `await`: a checagem do saldo
        // e o débito precisam acontecer sem interrupção.
        guard amount.cents > 0 else { throw BankError.invalidAmount }
        let account = try accountRecord()
        guard amount.cents <= account.balanceInCents else { throw BankError.insufficientFunds }

        let title = "Pix enviado — \(recipient.name)"
        let transaction = Transaction(
            id: UUID(),
            title: title,
            category: try category(forPlace: title),
            amount: Decimal(cents: amount.cents),
            kind: .expense,
            date: Date(),
            source: account.model.source
        )
        try commit {
            account.balanceInCents -= amount.cents
            modelContext.insert(TransactionRecord(transaction))
            try linkBillPayments(on: [transaction.date])
        }
        return transaction
    }

    func setCard(id: UUID, isBlocked: Bool) async throws -> PaymentCard {
        try await simulateLatency()
        let descriptor = FetchDescriptor<CardRecord>(predicate: #Predicate { $0.id == id })
        guard let record = try modelContext.fetch(descriptor).first else { throw BankError.cardNotFound }
        record.isBlocked = isBlocked
        try commit()
        return record.model
    }

    // MARK: - Categorias

    func fetchCategories() async throws -> [TransactionCategory] {
        try await simulateLatency()
        return try categoryRecords().map(\.model)
    }

    func addCategory(_ category: TransactionCategory) async throws {
        try await simulateLatency()
        let records = try categoryRecords()
        let category = try validated(category, among: records)
        modelContext.insert(CategoryRecord(category, position: (records.map(\.position).max() ?? -1) + 1))
        try commit()
    }

    func updateCategory(_ category: TransactionCategory) async throws {
        try await simulateLatency()
        let records = try categoryRecords()
        guard let record = records.first(where: { $0.id == category.id }) else { throw BankError.categoryNotFound }
        record.update(with: try validated(category, among: records))
        try commit()
    }

    func transactionCount(inCategory id: String) async throws -> Int {
        try await simulateLatency()
        try seedIfNeeded()
        try seedCategoriesIfNeeded()
        return try modelContext.fetchCount(FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.category == id }))
    }

    func deleteCategory(id: String, movingTransactionsTo destinationID: String) async throws {
        try await simulateLatency()
        guard id != TransactionCategory.other.id else { throw BankError.requiredCategory }
        let records = try categoryRecords()
        guard let record = records.first(where: { $0.id == id }),
              id != destinationID, records.contains(where: { $0.id == destinationID })
        else { throw BankError.categoryNotFound }

        // Mover e apagar vão na mesma gravação: uma falha no meio não deixa transação sem categoria.
        let descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.category == id })
        for transaction in try modelContext.fetch(descriptor) { transaction.category = destinationID }
        for rule in try modelContext.fetch(FetchDescriptor<PlaceRuleRecord>(predicate: #Predicate { $0.categoryID == id })) {
            rule.categoryID = destinationID
        }
        for bill in try modelContext.fetch(FetchDescriptor<BillRecord>(predicate: #Predicate { $0.categoryID == id })) {
            bill.categoryID = destinationID
        }
        modelContext.delete(record)
        try commit()
    }

    private func validated(_ category: TransactionCategory, among records: [CategoryRecord]) throws -> TransactionCategory {
        var category = category
        category.name = try TransactionCategory.validName(category.name)
        if let limit = category.monthlyLimit, limit.cents <= 0 { category.monthlyLimit = nil }
        let isDuplicate = records.contains { $0.id != category.id && $0.model.hasSameName(as: category) }
        if isDuplicate { throw BankError.duplicateCategoryName }
        return category
    }

    func categoryRecords() throws -> [CategoryRecord] {
        try seedIfNeeded()
        try seedCategoriesIfNeeded()
        return try modelContext.fetch(FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.position)]))
    }

    // MARK: - Um lançamento

    func fetchTransactionDetail(id: UUID) async throws -> TransactionDetail {
        try await simulateLatency()
        // As categorias vêm antes: em um banco antigo, é essa leitura que troca o nome gravado na transação pelo `id`.
        let categories = try categoryRecords().map(\.model)
        let record = try transactionRecord(id: id)
        let source = try record.sourceID.map { try sourcesByID()[$0] } ?? accountRecord().model.source
        let category = categories.first { $0.id == record.category } ?? categories.first { $0.id == TransactionCategory.other.id }
        return TransactionDetail(
            transaction: record.model(source: source, category: category ?? .other),
            categories: categories,
            placeCategoryID: try placeRule(for: record.title)?.categoryID
        )
    }

    func updateTransaction(id: UUID, with edit: TransactionEdit) async throws {
        try await simulateLatency()
        guard try categoryRecords().contains(where: { $0.id == edit.categoryID }) else { throw BankError.categoryNotFound }
        let record = try transactionRecord(id: id)
        let rule = try placeRule(for: record.title)

        record.category = edit.categoryID
        // Igual à regra não é uma escolha: a transação continua acompanhando o `purpose`.
        let purpose = TransactionPurpose(rawValue: record.purposeRawValue) ?? .regular
        record.countsInTotalsChoice = edit.countsInTotals == purpose.countsInTotals ? nil : edit.countsInTotals
        switch edit.placeRule {
        case .keep: break
        case .remove: if let rule { modelContext.delete(rule) }
        case .set:
            if let rule {
                rule.categoryID = edit.categoryID
            } else {
                modelContext.insert(PlaceRuleRecord(place: TransactionPlace.key(for: record.title), categoryID: edit.categoryID))
            }
        }
        try commit()
    }

    func deleteTransaction(id: UUID) async throws {
        try await simulateLatency()
        let record = try transactionRecord(id: id)
        guard record.isManual else { throw BankError.requiredTransaction }
        let date = record.date
        try commit {
            modelContext.delete(record)
            // Se era um lado de uma transferência, o outro volta a contar.
            try recognizePurposes(from: date, to: date)
            // Se pagava uma conta fixa, outro lançamento do mês pode ser o pagamento.
            try linkBillPayments(on: [date])
        }
    }

    private func transactionRecord(id: UUID) throws -> TransactionRecord {
        let descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.id == id })
        guard let record = try modelContext.fetch(descriptor).first else { throw BankError.transactionNotFound }
        return record
    }

    private func placeRule(for title: String) throws -> PlaceRuleRecord? {
        let place = TransactionPlace.key(for: title)
        return try modelContext.fetch(FetchDescriptor<PlaceRuleRecord>(predicate: #Predicate { $0.place == place })).first
    }

    private func categoryIDsByPlace() throws -> [String: String] {
        let rules = try modelContext.fetch(FetchDescriptor<PlaceRuleRecord>())
        return Dictionary(uniqueKeysWithValues: rules.map { ($0.place, $0.categoryID) })
    }

    /// Onde entra um gasto novo: na categoria escolhida para o lugar, na da conta fixa com este nome ou na de reserva.
    private func category(forPlace title: String) throws -> TransactionCategory {
        let categories = try categoriesByID()
        let id = try placeRule(for: title)?.categoryID ?? billCategoryIDsByPlace()[TransactionPlace.key(for: title)]
        let chosen = id.flatMap { categories[$0] }
        // A pessoa pode ter mudado o nome ou o ícone da de reserva.
        return chosen ?? categories[TransactionCategory.other.id] ?? .other
    }

    // MARK: - Lançamento à mão

    func fetchNewTransactionOptions() async throws -> NewTransactionOptions {
        try await simulateLatency()
        let categories = try categoryRecords().map(\.model)
        let accounts = try accountsMainFirst()
        let cards = try modelContext.fetch(FetchDescriptor<CardRecord>(sortBy: [SortDescriptor(\.typeRawValue)]))
        // O físico e o virtual do mesmo banco têm o mesmo nome e a mesma fatura: basta um.
        var names: Set<String> = []
        let sources = ([.cash] + accounts.map(\.source) + cards.map(\.model.source)).filter { names.insert($0.name).inserted }
        return NewTransactionOptions(categories: categories, sources: sources, categoryIDsByPlace: try categoryIDsByPlace())
    }

    func addTransaction(_ new: NewTransaction) async throws {
        try await simulateLatency()
        guard new.amount.cents > 0 else { throw BankError.invalidAmount }
        guard new.date <= Date() else { throw BankError.futureTransaction }
        let title = try NewTransaction.validTitle(new.title)
        let categories = try categoriesByID()
        guard let source = try sourcesByID()[new.sourceID] else { throw BankError.sourceNotFound }
        guard source.accepts(new.kind) else { throw BankError.incomeOnCard }
        guard let category = new.kind == .income ? .other : categories[new.categoryID] else { throw BankError.categoryNotFound }
        let transaction = Transaction(
            id: UUID(), title: title, category: category, amount: new.amount, kind: new.kind, date: new.date,
            source: source, isManual: true
        )
        try commit {
            modelContext.insert(TransactionRecord(transaction))
            try recognizePurposes(from: new.date, to: new.date)
            if new.repeatsMonthly, new.kind == .expense { try addBillIfNew(paidBy: transaction, from: source) }
            try linkBillPayments(on: [new.date])
        }
    }

    // MARK: - Lançamentos do banco

    /// Recebe os lançamentos do banco. Repetir o envio é seguro: o que já existe na conta é atualizado pelo `externalID`.
    /// Um valor inválido recusa o envio inteiro, sem gravar uma parte.
    func importTransactions(_ imported: [ImportedTransaction]) async throws {
        try await simulateLatency()
        guard imported.allSatisfy({ $0.amount.cents > 0 }) else { throw BankError.invalidAmount }
        try seedIfNeeded()
        try seedCategoriesIfNeeded()
        try commit { try merge(imported) }
    }

    /// Não grava: quem chama grava tudo de uma vez.
    private func merge(_ imported: [ImportedTransaction]) throws {
        var dates = imported.map(\.date)
        var records = try importedRecords(withKeys: Set(imported.map(\.key)))
        // A escolha da pessoa vale mais que a da conta fixa, e as duas mais que a do banco.
        let categoryByPlace = try billCategoryIDsByPlace().merging(categoryIDsByPlace()) { _, chosen in chosen }
        for item in imported {
            if let record = records[item.key] {
                // Se o banco mudou a data, o par que ficou na antiga também precisa ser refeito.
                dates.append(record.date)
                record.update(with: item)
                continue
            }
            let transaction = Transaction(
                id: UUID(), title: item.title, category: .other, amount: item.amount, kind: item.kind, date: item.date,
                source: item.source, installment: item.installment, isPending: item.isPending
            )
            let record = TransactionRecord(transaction, externalID: item.externalID)
            if let id = categoryByPlace[TransactionPlace.key(for: item.title)] ?? item.categoryID { record.category = id }
            modelContext.insert(record)
            records[item.key] = record
        }
        if let first = dates.min(), let last = dates.max() { try recognizePurposes(from: first, to: last) }
        try linkBillPayments(on: dates)
    }

    private func importedRecords(
        withKeys keys: Set<ImportedTransaction.Key>
    ) throws -> [ImportedTransaction.Key: TransactionRecord] {
        let descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.externalID != nil })
        var records: [ImportedTransaction.Key: TransactionRecord] = [:]
        for record in try modelContext.fetch(descriptor) {
            if let key = record.importedKey, keys.contains(key) { records[key] = record }
        }
        return records
    }

    /// Refaz também os dias em volta: o outro lado de uma transferência pode ter chegado, ou mudado, em outro envio.
    /// Lê o dobro deles, para nenhum dos refeitos perder o próprio par.
    func recognizePurposes(from first: Date, to last: Date) throws {
        let gap = PurposeRecognizer.longestGap
        let changed = first.addingTimeInterval(-gap)...last.addingTimeInterval(gap)
        let start = first.addingTimeInterval(-2 * gap)
        let end = last.addingTimeInterval(2 * gap)
        let descriptor = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.date >= start && $0.date <= end })
        let records = try modelContext.fetch(descriptor)
        let accounts = try modelContext.fetch(FetchDescriptor<AccountRecord>())
        let mainSource = accounts.first(where: \.isMain)?.model.source
        let sources = try sourcesByID()
        let recognizer = PurposeRecognizer(
            accounts: accounts.map(\.model),
            cards: try modelContext.fetch(FetchDescriptor<CardRecord>()).map(\.model)
        )
        let purposes = recognizer.purposes(of: records.map { record in
            // A categoria não entra na conta.
            record.model(source: record.sourceID.map { sources[$0] } ?? mainSource, category: .other)
        })
        for record in records where changed.contains(record.date) {
            record.purposeRawValue = (purposes[record.id] ?? .regular).rawValue
        }
    }

    // MARK: - Apoio

    func simulateLatency() async throws {
        if latency > .zero { try await Task.sleep(for: latency) }
    }

    private func accountsMainFirst() throws -> [Account] {
        let records = try modelContext.fetch(FetchDescriptor<AccountRecord>(sortBy: [SortDescriptor(\.institution)]))
        return (records.filter(\.isMain) + records.filter { !$0.isMain }).map(\.model)
    }

    func sourcesByID() throws -> [UUID: TransactionSource] {
        let accounts = try modelContext.fetch(FetchDescriptor<AccountRecord>()).map(\.model.source)
        let cards = try modelContext.fetch(FetchDescriptor<CardRecord>()).map(\.model.source)
        return Dictionary(uniqueKeysWithValues: ([.cash] + accounts + cards).map { ($0.id, $0) })
    }

    func categoriesByID() throws -> [String: TransactionCategory] {
        let categories = try categoryRecords().map(\.model)
        return Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
    }

    /// Cria as categorias na primeira abertura e, em um banco da 0.0.1, troca o nome gravado em cada transação pelo `id`.
    /// Tudo em uma gravação só: se ela falhar, a próxima leitura tenta de novo desde o começo.
    private func seedCategoriesIfNeeded() throws {
        guard try modelContext.fetchCount(FetchDescriptor<CategoryRecord>()) == 0 else { return }
        for (position, category) in TransactionCategory.defaults.enumerated() {
            modelContext.insert(CategoryRecord(category, position: position))
        }
        for record in try modelContext.fetch(FetchDescriptor<TransactionRecord>()) {
            if let id = CategoryRecord.idsByOldName[record.category] { record.category = id }
        }
        try save()
    }

    /// A conta principal: é dela que sai o Pix.
    private func accountRecord() throws -> AccountRecord {
        try seedIfNeeded()
        let descriptor = FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.isMain })
        guard let record = try modelContext.fetch(descriptor).first else {
            throw BankError.unavailable
        }
        return record
    }

    func seedIfNeeded() throws {
        guard try modelContext.fetchCount(FetchDescriptor<AccountRecord>()) == 0 else { return }
        try save {
            modelContext.insert(AccountRecord(SeedData.account, isMain: true))
            modelContext.insert(AccountRecord(SeedData.secondAccount, isMain: false))
            SeedData.cards.forEach { modelContext.insert(CardRecord($0)) }
            SeedData.bills.forEach { modelContext.insert(BillRecord($0)) }
            try merge(SeedData.transactions())
        }
    }

    func commit(_ changes: () throws -> Void = {}) throws {
        try save(changes)
        broadcaster.send()
    }

    /// Uma falha nas mudanças ou na gravação desfaz tudo: nada fica pela metade para a próxima gravação levar.
    private func save(_ changes: () throws -> Void = {}) throws {
        do {
            try changes()
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}
