import XCTest
@testable import Bank

/// As regras das categorias no repositório real, em memória.
final class CategoryRepositoryTests: XCTestCase {
    private let pets = TransactionCategory(id: "pets-1", name: "Pets", symbol: .pets, monthlyLimit: Decimal(string: "150.50"))

    private func makeRepository() throws -> SwiftDataBankRepository {
        SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    func testFirstAccessHasTheDefaultCategories() async throws {
        let categories = try await makeRepository().fetchCategories()
        XCTAssertEqual(categories, TransactionCategory.defaults)
    }

    func testANewCategoryGoesToTheEndWithATidyName() async throws {
        let repository = try makeRepository()
        var typed = pets
        typed.name = "  Pets \n"
        try await repository.addCategory(typed)
        let categories = try await repository.fetchCategories()
        XCTAssertEqual(categories, TransactionCategory.defaults + [pets])
    }

    func testChangesReachTheTransactionsAndWarnTheScreens() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions().filter { $0.category == .groceries }.map(\.id)
        XCTAssertFalse(before.isEmpty)
        var changes = repository.changes().makeAsyncIterator()

        let edited = TransactionCategory(id: "groceries", name: "Feira", symbol: .coffee, monthlyLimit: 900)
        try await repository.updateCategory(edited)

        let change: Void? = await changes.next()
        XCTAssertNotNil(change)
        let after = try await repository.fetchTransactions().filter { $0.category == edited }.map(\.id)
        XCTAssertEqual(after, before)
    }

    func testWhatHasNoCategoryUsesTheRequiredOneAsThePersonLeftIt() async throws {
        let repository = try makeRepository()
        let edited = TransactionCategory(id: "other", name: "Diversos", symbol: .music)
        try await repository.updateCategory(edited)
        try await repository.importTransactions([ImportedTransaction(
            externalID: "1", title: "Sem categoria", amount: 1, kind: .expense, date: Date(), source: SeedData.account.source
        )])
        let received = try await repository.fetchTransactions().first { $0.title == "Sem categoria" }
        XCTAssertEqual(received?.category, edited)
    }

    func testBadNamesAreRefused() async throws {
        let repository = try makeRepository()
        let long = String(repeating: "a", count: TransactionCategory.maximumNameLength + 1)
        for (name, error) in [("", BankError.emptyCategoryName), ("  \n", .emptyCategoryName), (long, .longCategoryName)] {
            await assertThrows(error) {
                try await repository.addCategory(TransactionCategory(id: "x", name: name, symbol: .pets))
            }
        }
        for name in ["Saúde", " saude "] {
            await assertThrows(.duplicateCategoryName) {
                try await repository.addCategory(TransactionCategory(id: "x", name: name, symbol: .pets))
            }
        }
        await assertThrows(.duplicateCategoryName) {
            try await repository.updateCategory(TransactionCategory(id: "gifts", name: "Mercado", symbol: .gifts))
        }
        let categories = try await repository.fetchCategories()
        XCTAssertEqual(categories, TransactionCategory.defaults)

        // O próprio nome, escrito de outro jeito, não é repetido.
        try await repository.updateCategory(TransactionCategory(id: "health", name: "saude", symbol: .health))
    }

    /// Dois toques que passem pela tela ainda encontram a regra no banco.
    func testTheSameNameAtTheSameTimeEntersOnce() async throws {
        let repository = try makeRepository()
        let successes = await withTaskGroup(of: Bool.self) { group in
            for index in 0..<5 {
                let category = TransactionCategory(id: "new-\(index)", name: "Pets", symbol: .pets)
                group.addTask { (try? await repository.addCategory(category)) != nil }
            }
            return await group.reduce(0) { $0 + ($1 ? 1 : 0) }
        }
        let categories = try await repository.fetchCategories()
        XCTAssertEqual(successes, 1)
        XCTAssertEqual(categories.count, TransactionCategory.defaults.count + 1)
    }

    func testDeletingMovesTheTransactionsAndLosesNone() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions()
        let moved = Set(before.filter { $0.category == .groceries }.map(\.id))
        let count = try await repository.transactionCount(inCategory: "groceries")
        XCTAssertEqual(count, moved.count)
        XCTAssertGreaterThan(count, 0)

        try await repository.deleteCategory(id: "groceries", movingTransactionsTo: "gifts")

        let after = try await repository.fetchTransactions()
        let categories = try await repository.fetchCategories()
        XCTAssertEqual(after.map(\.id), before.map(\.id))
        XCTAssertTrue(after.filter { moved.contains($0.id) }.allSatisfy { $0.category == .gifts })
        XCTAssertEqual(categories, TransactionCategory.defaults.filter { $0 != .groceries })
    }

    /// As transações iniciais entram junto com as categorias, seja qual for a primeira tela a pedir dados.
    func testCategoriesDoNotDependOnAnotherScreenLoadingFirst() async throws {
        let counting = try makeRepository()
        let count = try await counting.transactionCount(inCategory: "groceries")
        XCTAssertGreaterThan(count, 0)

        let deleting = try makeRepository()
        try await deleting.deleteCategory(id: "groceries", movingTransactionsTo: "gifts")
        let moved = try await deleting.transactionCount(inCategory: "gifts")
        XCTAssertGreaterThanOrEqual(moved, count)
    }

    func testRefusedDeletionsChangeNothing() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions()
        await assertThrows(.requiredCategory) {
            try await repository.deleteCategory(id: "other", movingTransactionsTo: "gifts")
        }
        for (id, destination) in [("groceries", "groceries"), ("groceries", "sumiu"), ("sumiu", "gifts")] {
            await assertThrows(.categoryNotFound) {
                try await repository.deleteCategory(id: id, movingTransactionsTo: destination)
            }
        }
        await assertThrows(.categoryNotFound) { try await repository.updateCategory(pets) }

        let after = try await repository.fetchTransactions()
        let categories = try await repository.fetchCategories()
        XCTAssertEqual(after, before)
        XCTAssertEqual(categories, TransactionCategory.defaults)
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
