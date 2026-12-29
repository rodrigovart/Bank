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
        return try modelContext.fetch(descriptor).map(\.model)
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
            category: .pix,
            amount: Decimal(cents: amount.cents),
            kind: .expense,
            date: Date()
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

    private func accountRecord() throws -> AccountRecord {
        try seedIfNeeded()
        guard let record = try modelContext.fetch(FetchDescriptor<AccountRecord>()).first else {
            throw BankError.unavailable
        }
        return record
    }

    private func seedIfNeeded() throws {
        guard try modelContext.fetchCount(FetchDescriptor<AccountRecord>()) == 0 else { return }
        modelContext.insert(AccountRecord(SeedData.account))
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
