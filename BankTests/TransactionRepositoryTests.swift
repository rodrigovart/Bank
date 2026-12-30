import XCTest
@testable import Bank

/// As regras de corrigir um lançamento no repositório real, em memória.
final class TransactionRepositoryTests: XCTestCase {
    private func makeRepository() throws -> SwiftDataBankRepository {
        SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    private func edit(_ categoryID: String, counts: Bool = true, _ rule: TransactionEdit.PlaceRule = .keep) -> TransactionEdit {
        TransactionEdit(categoryID: categoryID, countsInTotals: counts, placeRule: rule)
    }

    /// O próximo lançamento de um lugar, como o banco o manda: sem saber a categoria.
    private func receive(_ title: String, in repository: SwiftDataBankRepository) async throws -> Transaction {
        let known = Set(try await repository.fetchTransactions().map(\.id))
        try await repository.importTransactions([ImportedTransaction(
            externalID: UUID().uuidString, title: title, amount: 1, kind: .expense, date: Date(), source: SeedData.account.source
        )])
        let transactions = try await repository.fetchTransactions()
        return try XCTUnwrap(transactions.first { !known.contains($0.id) })
    }

    func testChangingOneTransactionLeavesTheOthersAndWarnsTheScreens() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions()
        let id = try XCTUnwrap(before.first { $0.category == .groceries }).id
        var changes = repository.changes().makeAsyncIterator()

        try await repository.updateTransaction(id: id, with: edit("gifts", counts: false))

        let change: Void? = await changes.next()
        XCTAssertNotNil(change)
        let after = try await repository.fetchTransactions()
        let changed = try XCTUnwrap(after.first { $0.id == id })
        XCTAssertEqual(changed.category, .gifts)
        XCTAssertFalse(changed.countsInTotals)
        XCTAssertEqual(after.filter { $0.id != id }, before.filter { $0.id != id })
    }

    func testTheDetailMatchesTheList() async throws {
        let repository = try makeRepository()
        for transaction in try await repository.fetchTransactions() {
            let detail = try await repository.fetchTransactionDetail(id: transaction.id)
            XCTAssertEqual(detail, TransactionDetail(transaction: transaction, categories: TransactionCategory.defaults, placeCategoryID: nil))
        }
    }

    func testTheNextTransactionInThePlaceUsesTheChosenCategory() async throws {
        let repository = try makeRepository()
        let first = try await receive("Padaria", in: repository)
        XCTAssertEqual(first.category, .other)

        try await repository.updateTransaction(id: first.id, with: edit("gifts", .set))
        let second = try await receive("Padaria", in: repository)
        XCTAssertEqual(second.category, .gifts)

        // Só esta: a regra continua.
        try await repository.updateTransaction(id: second.id, with: edit("health"))
        let third = try await receive("Padaria", in: repository)
        XCTAssertEqual(third.category, .gifts)

        try await repository.updateTransaction(id: third.id, with: edit("health", .set))
        let fourth = try await receive("Padaria", in: repository)
        XCTAssertEqual(fourth.category, .health)

        try await repository.updateTransaction(id: fourth.id, with: edit("health", .remove))
        let fifth = try await receive("Padaria", in: repository)
        XCTAssertEqual(fifth.category, .other)
    }

    /// Sem mover a regra, o lugar voltaria para a categoria de reserva sem ninguém pedir.
    func testDeletingACategoryMovesTheRuleOfThePlace() async throws {
        let repository = try makeRepository()
        let first = try await receive("Padaria", in: repository)
        try await repository.updateTransaction(id: first.id, with: edit("gifts", .set))
        try await repository.deleteCategory(id: "gifts", movingTransactionsTo: "health")
        let second = try await receive("Padaria", in: repository)
        XCTAssertEqual(second.category, .health)
    }

    func testRefusedChangesSaveNothing() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions()
        let id = try XCTUnwrap(before.first).id
        do {
            try await repository.updateTransaction(id: id, with: edit("sumiu", .set))
            XCTFail("A categoria não existe")
        } catch { XCTAssertEqual(error as? BankError, .categoryNotFound) }
        do {
            try await repository.updateTransaction(id: UUID(), with: edit("gifts", .set))
            XCTFail("O lançamento não existe")
        } catch { XCTAssertEqual(error as? BankError, .transactionNotFound) }
        do {
            _ = try await repository.fetchTransactionDetail(id: UUID())
            XCTFail("O lançamento não existe")
        } catch { XCTAssertEqual(error as? BankError, .transactionNotFound) }
        let after = try await repository.fetchTransactions()
        XCTAssertEqual(after, before)
    }

    func testThePlaceIsTheSameHoweverTheBankWritesIt() {
        XCTAssertEqual(TransactionPlace.key(for: " PADARIA  São João "), TransactionPlace.key(for: "Padaria Sao Joao"))
        XCTAssertNotEqual(TransactionPlace.key(for: "Padaria"), TransactionPlace.key(for: "Padaria Aurora"))
    }
}
