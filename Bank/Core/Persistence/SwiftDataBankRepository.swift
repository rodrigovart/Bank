import Foundation
import SwiftData

/// Banco local: guarda tudo com SwiftData e aplica as regras das operações.
/// Por ser um actor, duas transferências nunca leem o mesmo saldo ao mesmo tempo.
actor SwiftDataBankRepository: ModelActor, BankRepository {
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
        return try modelContext.fetch(descriptor).map { record in
            // Conta que não existe mais fica sem nome. Só a transação antiga, sem conta gravada, é da principal.
            let source = record.sourceID.map { sources[$0] } ?? mainSource
            return record.model(source: source, category: categories[record.category] ?? .other)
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
            category: .other,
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
        try seedCategoriesIfNeeded()
        let categories = try modelContext.fetch(FetchDescriptor<CategoryRecord>()).map(\.model)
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
