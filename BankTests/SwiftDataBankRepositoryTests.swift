import SwiftData
import XCTest
@testable import Bank

final class SwiftDataBankRepositoryTests: XCTestCase {
    private func makeRepository() throws -> SwiftDataBankRepository {
        SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    func testFirstAccessSeedsAccountTransactionsAndCards() async throws {
        let repository = try makeRepository()
        let accounts = try await repository.fetchAccounts()
        let transactions = try await repository.fetchTransactions()
        let cards = try await repository.fetchCards()

        XCTAssertEqual(accounts.first?.balance, Decimal(string: "12480.90"))
        XCTAssertFalse(transactions.isEmpty)
        XCTAssertEqual(cards.count, 2)
    }

    func testTransactionsComeNewestFirst() async throws {
        let dates = try await makeRepository().fetchTransactions().map(\.date)
        XCTAssertEqual(dates, dates.sorted(by: >))
    }

    func testTransactionsSayWhereTheyCameFrom() async throws {
        let container = try BankStore.makeContainer(inMemory: true)
        let repository = SwiftDataBankRepository(modelContainer: container)
        let names = Set(try await repository.fetchTransactions().map { $0.source?.name })
        XCTAssertEqual(names, ["Bank", "Cartão Bank", "Banco Horizonte"])

        let context = ModelContext(container)
        let lost = Transaction(
            id: UUID(), title: "Conta desconectada", category: .other, amount: 1, kind: .expense, date: Date(),
            source: TransactionSource(id: UUID(), kind: .account, institution: "Outro")
        )
        context.insert(TransactionRecord(lost))
        try context.save()

        let found = try await repository.fetchTransactions().first { $0.id == lost.id }
        XCTAssertNil(try XCTUnwrap(found).source, "A transação de uma conta que saiu do app não é da principal")
    }

    func testPurposeIsStored() async throws {
        let transactions = try await makeRepository().fetchTransactions()
        XCTAssertEqual(transactions.filter { $0.purpose == .cardBill }.count, 1)
        // O que sai de uma conta entra na outra.
        XCTAssertEqual(transactions.filter { $0.purpose == .ownTransfer }.reduce(0) { $0 + $1.signedAmount }, 0)
    }

    func testCategoriesAreStoredAndRenamedWithoutLosingTransactions() async throws {
        let container = try BankStore.makeContainer(inMemory: true)
        let repository = SwiftDataBankRepository(modelContainer: container)
        let before = try await repository.fetchTransactions().filter { $0.category == .groceries }
        XCTAssertFalse(before.isEmpty)

        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.position)]))
        XCTAssertEqual(records.map(\.model), TransactionCategory.defaults)
        records[0].name = "Compras da casa"
        try context.save()

        let after = try await repository.fetchTransactions().filter { $0.category.id == TransactionCategory.groceries.id }
        XCTAssertEqual(after.map(\.id), before.map(\.id))
        XCTAssertEqual(Set(after.map(\.label)), ["Compras da casa"])
    }

    /// Outro valor deixaria as transações já gravadas sem categoria e sem ícone.
    func testStoredCategoriesKeepTheirNames() {
        XCTAssertEqual(TransactionCategory.defaults.map(\.id), [
            "groceries", "restaurants", "transport", "utilities", "health", "supplies", "entertainment", "subscriptions",
            "clothing", "beauty", "gifts", "electronics", "rent", "education", "other",
        ])
        XCTAssertEqual(CategorySymbol.allCases.map(\.rawValue), [
            "groceries", "food", "transport", "utilities", "health", "supplies", "entertainment", "subscriptions",
            "clothing", "beauty", "gifts", "electronics", "housing", "education", "other",
            "pets", "travel", "fitness", "coffee", "children", "repairs", "music",
        ])
    }

    func testInstallmentAndPendingAreStored() async throws {
        let transactions = try await makeRepository().fetchTransactions()
        XCTAssertEqual(
            transactions.compactMap(\.installment),
            [Installment(number: 2, total: 3), Installment(number: 1, total: 3)]
        )
        XCTAssertEqual(transactions.filter(\.isPending).map(\.title), ["Padaria"])
    }

    func testDataSurvivesANewRepositoryOnTheSameFile() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }

        let first = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        try await first.addTransaction(.sample())
        let accounts = try await first.fetchAccounts()
        let transactions = try await first.fetchTransactions()
        XCTAssertEqual(transactions.first?.isManual, true)

        let second = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        let accountsAfter = try await second.fetchAccounts()
        let transactionsAfter = try await second.fetchTransactions()
        XCTAssertEqual(accountsAfter, accounts)
        XCTAssertEqual(transactionsAfter, transactions)
    }
}
