import SwiftData
import XCTest
@testable import Bank

final class SwiftDataBankRepositoryTests: XCTestCase {
    private func makeRepository() throws -> SwiftDataBankRepository {
        SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    func testFirstAccessSeedsAccountTransactionsAndCards() async throws {
        let repository = try makeRepository()
        let account = try await repository.fetchAccount()
        let transactions = try await repository.fetchTransactions()
        let cards = try await repository.fetchCards()

        XCTAssertEqual(account.balance, Decimal(string: "12480.90"))
        XCTAssertFalse(transactions.isEmpty)
        XCTAssertEqual(cards.count, 2)
    }

    func testTransactionsComeNewestFirst() async throws {
        let dates = try await makeRepository().fetchTransactions().map(\.date)
        XCTAssertEqual(dates, dates.sorted(by: >))
    }

    func testPixDebitsBalanceAndEntersStatement() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchAccount()

        let sent = try await repository.sendPix(to: .ana, amount: Decimal(string: "100.10")!)

        let after = try await repository.fetchAccount()
        let transactions = try await repository.fetchTransactions()
        XCTAssertEqual(after.balance, before.balance - Decimal(string: "100.10")!)
        XCTAssertEqual(transactions.first, sent)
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

    func testPixLeavesOtherAccountsAlone() async throws {
        let container = try BankStore.makeContainer(inMemory: true)
        let repository = SwiftDataBankRepository(modelContainer: container)
        let account = try await repository.fetchAccount()
        XCTAssertEqual(account.institution, "Bank")

        let sent = try await repository.sendPix(to: .ana, amount: account.balance)

        XCTAssertEqual(sent.source, account.source)
        let others = try ModelContext(container).fetch(FetchDescriptor<AccountRecord>(predicate: #Predicate { !$0.isMain }))
        XCTAssertEqual(others.map(\.model.balance), [SeedData.secondAccount.balance])
    }

    func testPixCanUseTheWholeBalance() async throws {
        let repository = try makeRepository()
        let balance = try await repository.fetchAccount().balance
        _ = try await repository.sendPix(to: .ana, amount: balance)
        let after = try await repository.fetchAccount()
        XCTAssertEqual(after.balance, 0)
    }

    func testRejectedPixChangesNothing() async throws {
        let repository = try makeRepository()
        let account = try await repository.fetchAccount()
        let transactions = try await repository.fetchTransactions()

        await assertThrows(.insufficientFunds) {
            _ = try await repository.sendPix(to: .ana, amount: account.balance + 1)
        }
        await assertThrows(.invalidAmount) {
            _ = try await repository.sendPix(to: .ana, amount: 0)
        }

        let accountAfter = try await repository.fetchAccount()
        let transactionsAfter = try await repository.fetchTransactions()
        XCTAssertEqual(accountAfter, account)
        XCTAssertEqual(transactionsAfter, transactions)
    }

    func testConcurrentPixNeverOverdraws() async throws {
        let repository = try makeRepository()
        let balance = try await repository.fetchAccount().balance

        let successes = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<5 {
                group.addTask { (try? await repository.sendPix(to: .ana, amount: balance)) != nil }
            }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }

        let after = try await repository.fetchAccount()
        XCTAssertEqual(successes, 1)
        XCTAssertEqual(after.balance, 0)
    }

    func testDataSurvivesANewRepositoryOnTheSameFile() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }

        let first = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        let sent = try await first.sendPix(to: .ana, amount: 50)
        let expected = try await first.fetchAccount()

        let second = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        let account = try await second.fetchAccount()
        let transactions = try await second.fetchTransactions()
        XCTAssertEqual(account, expected)
        XCTAssertEqual(transactions.first?.id, sent.id)
    }

    func testSameKeyAlwaysFindsTheSameRecipient() async throws {
        let key = try XCTUnwrap(PixKey("12345678909"))
        let first = try await makeRepository().findRecipient(key: key)
        let second = try await makeRepository().findRecipient(key: key)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.key, key)
    }

    func testChangesNotifiesAfterPix() async throws {
        let repository = try makeRepository()
        var changes = repository.changes().makeAsyncIterator()
        _ = try await repository.sendPix(to: .ana, amount: 10)
        let change: Void? = await changes.next()
        XCTAssertNotNil(change)
    }

    private func assertThrows(
        _ expected: BankError,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ operation: () async throws -> Void
    ) async {
        do {
            try await operation()
            XCTFail("Deveria falhar com \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? BankError, expected, file: file, line: line)
        }
    }
}
