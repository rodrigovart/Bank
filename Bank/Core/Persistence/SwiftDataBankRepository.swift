import Foundation
import SwiftData

/// Banco local: guarda tudo com SwiftData e aplica as regras das operações.
/// Por ser um actor, duas transferências nunca leem o mesmo saldo ao mesmo tempo.
actor SwiftDataBankRepository: ModelActor, BankRepository, CategoryRepository {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor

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

    func fetchTransactions() async throws -> [Transaction] {
        try await simulateLatency()
        try seedIfNeeded()
        let descriptor = FetchDescriptor<TransactionRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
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

        let transaction = Transaction(
            id: UUID(),
            title: "Pix enviado — \(recipient.name)",
            // A pessoa pode ter mudado o nome ou o ícone dela.
            category: try categoriesByID()[TransactionCategory.other.id] ?? .other,
            amount: Decimal(cents: amount.cents),
            kind: .expense,
            date: Date(),
            source: account.model.source
        )
        account.balanceInCents -= amount.cents
        modelContext.insert(TransactionRecord(transaction))
        try commit()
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
        modelContext.delete(record)
        try commit()
    }

    private func validated(_ category: TransactionCategory, among records: [CategoryRecord]) throws -> TransactionCategory {
        guard let name = TransactionCategory.validName(category.name) else { throw BankError.invalidCategoryName }
        var category = category
        category.name = name
        if let limit = category.monthlyLimit, limit.cents <= 0 { category.monthlyLimit = nil }
        let isDuplicate = records.contains { $0.id != category.id && $0.model.hasSameName(as: category) }
        if isDuplicate { throw BankError.duplicateCategoryName }
        return category
    }

    private func categoryRecords() throws -> [CategoryRecord] {
        try seedIfNeeded()
        try seedCategoriesIfNeeded()
        return try modelContext.fetch(FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.position)]))
    }

    // MARK: - Apoio

    private func simulateLatency() async throws {
        if latency > .zero { try await Task.sleep(for: latency) }
    }

    private func sourcesByID() throws -> [UUID: TransactionSource] {
        let accounts = try modelContext.fetch(FetchDescriptor<AccountRecord>()).map(\.model.source)
        let cards = try modelContext.fetch(FetchDescriptor<CardRecord>()).map(\.model.source)
        return Dictionary(uniqueKeysWithValues: (accounts + cards).map { ($0.id, $0) })
    }

    private func categoriesByID() throws -> [String: TransactionCategory] {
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

    /// A conta principal: é dela o saldo do Início, e é dela que sai o Pix.
    private func accountRecord() throws -> AccountRecord {
        try seedIfNeeded()
        let descriptor = FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.isMain })
        guard let record = try modelContext.fetch(descriptor).first else {
            throw BankError.unavailable
        }
        return record
    }

    private func seedIfNeeded() throws {
        guard try modelContext.fetchCount(FetchDescriptor<AccountRecord>()) == 0 else { return }
        modelContext.insert(AccountRecord(SeedData.account, isMain: true))
        modelContext.insert(AccountRecord(SeedData.secondAccount, isMain: false))
        SeedData.transactions().forEach { modelContext.insert(TransactionRecord($0)) }
        SeedData.cards.forEach { modelContext.insert(CardRecord($0)) }
        try save()
    }

    private func commit() throws {
        try save()
        broadcaster.send()
    }

    private func save() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }
}
