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
