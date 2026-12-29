import XCTest
@testable import Bank

/// As regras do lançamento à mão no repositório real, em memória.
final class ManualTransactionTests: XCTestCase {
    private func makeRepository() throws -> SwiftDataBankRepository {
        SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    private func new(
        _ title: String = "Feira do bairro", _ amount: Decimal = 45, _ kind: TransactionKind = .expense,
        category: String = "groceries", source: UUID = TransactionSource.cash.id, date: Date = Date()
    ) -> NewTransaction {
        NewTransaction(title: title, amount: amount, kind: kind, categoryID: category, sourceID: source, date: date)
    }

    func testCashEntersTheStatementWithoutTouchingTheBanks() async throws {
        let repository = try makeRepository()
        let accounts = try await repository.fetchAccounts()
        let before = try await repository.fetchTransactions()
        var changes = repository.changes().makeAsyncIterator()

        try await repository.addTransaction(new("  Feira   do bairro ", 45.999))

        let change: Void? = await changes.next()
        XCTAssertNotNil(change)
        let after = try await repository.fetchTransactions()
        let added = try XCTUnwrap(after.first(where: \.isManual))
        XCTAssertEqual(added.title, "Feira do bairro")
        XCTAssertEqual(added.amount, 46)
        XCTAssertEqual(added.category, .groceries)
        XCTAssertEqual(added.source, .cash)
        XCTAssertTrue(added.countsInTotals)
        XCTAssertEqual(after.filter { !$0.isManual }, before)
        let accountsAfter = try await repository.fetchAccounts()
        XCTAssertEqual(accountsAfter, accounts)
    }

    func testIncomeIgnoresTheCategory() async throws {
        let repository = try makeRepository()
        try await repository.addTransaction(new("Bico", 200, .income, category: "não existe"))
        let added = try await repository.fetchTransactions().first(where: \.isManual)
        XCTAssertEqual(added?.label, "Entrada")
    }

    func testInvalidEntriesAreRefused() async throws {
        let repository = try makeRepository()
        let count = try await repository.fetchTransactions().count
        await assertRefused(new("Feira", 0), .invalidAmount, by: repository)
        await assertRefused(new("Feira", -5), .invalidAmount, by: repository)
        // Menos de um centavo viraria zero ao gravar.
        await assertRefused(new("Feira", 0.004), .invalidAmount, by: repository)
        await assertRefused(new(" \n "), .emptyTransactionTitle, by: repository)
        await assertRefused(new(String(repeating: "a", count: 61)), .longTransactionTitle, by: repository)
        await assertRefused(new(category: "não existe"), .categoryNotFound, by: repository)
        await assertRefused(new(source: UUID()), .sourceNotFound, by: repository)
        await assertRefused(new("Bico", 200, .income, source: SeedData.cards[0].id), .incomeOnCard, by: repository)
        await assertRefused(new(date: Date().addingTimeInterval(60)), .futureTransaction, by: repository)
        let after = try await repository.fetchTransactions().count
        XCTAssertEqual(after, count)
    }

    func testTheOptionsStartWithCashAndDoNotRepeatTheCard() async throws {
        let repository = try makeRepository()
        let id = try await repository.sendPix(to: .ana, amount: 1).id
        try await repository.updateTransaction(id: id, with: TransactionEdit(categoryID: "gifts", countsInTotals: true, placeRule: .set))

        let options = try await repository.fetchNewTransactionOptions()

        XCTAssertEqual(options.categories, TransactionCategory.defaults)
        XCTAssertEqual(options.sources.map(\.name), ["Dinheiro", "Bank", "Banco Horizonte", "Cartão Bank"])
        XCTAssertEqual(options.categoryIDsByPlace, [TransactionPlace.key(for: "Pix enviado — Ana Martins"): "gifts"])
    }

    func testTheMainAccountComesFirst() async throws {
        let accounts = try await makeRepository().fetchAccounts()
        XCTAssertEqual(accounts.map(\.institution), ["Bank", "Banco Horizonte"])
    }

    func testAManualEntryCanBeDeleted() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions()
        try await repository.addTransaction(new())
        let id = try await manualID(in: repository)
        try await repository.deleteTransaction(id: id)
        let after = try await repository.fetchTransactions()
        XCTAssertEqual(after, before)
        do {
            try await repository.deleteTransaction(id: id)
            XCTFail("Não há mais o que apagar")
        } catch { XCTAssertEqual(error as? BankError, .transactionNotFound) }
    }

    /// Um Pix também nasce no app, mas moveu dinheiro: apagar esconderia para onde ele foi.
    func testWhatTheBankKnowsCannotBeDeleted() async throws {
        let repository = try makeRepository()
        let pix = try await repository.sendPix(to: .ana, amount: 1)
        for transaction in try await repository.fetchTransactions() {
            do {
                try await repository.deleteTransaction(id: transaction.id)
                XCTFail("Apagou \(transaction.title)")
            } catch { XCTAssertEqual(error as? BankError, .requiredTransaction) }
        }
        let after = try await repository.fetchTransactions()
        XCTAssertTrue(after.contains { $0.id == pix.id })
    }

    /// Os dois lados lançados à mão são uma transferência. Sem um deles, o outro volta a ser um gasto.
    func testAnEntryBetweenOwnAccountsLeavesTheTotalsWhileItHasAPair() async throws {
        let repository = try makeRepository()
        let accounts = try await repository.fetchAccounts()
        try await repository.addTransaction(new("Transferência para o Banco Horizonte", 77, source: accounts[0].id))
        try await repository.addTransaction(new("Transferência do Bank", 77, .income, source: accounts[1].id))
        var manual = try await repository.fetchTransactions().filter(\.isManual)
        XCTAssertEqual(manual.map(\.purpose), [.ownTransfer, .ownTransfer])

        let income = try XCTUnwrap(manual.first { $0.kind == .income })
        try await repository.deleteTransaction(id: income.id)
        manual = try await repository.fetchTransactions().filter(\.isManual)
        XCTAssertEqual(manual.map(\.purpose), [.regular])
    }

    private func manualID(in repository: SwiftDataBankRepository) async throws -> UUID {
        let transactions = try await repository.fetchTransactions()
        return try XCTUnwrap(transactions.first(where: \.isManual)).id
    }

    private func assertRefused(
        _ new: NewTransaction, _ expected: BankError, by repository: SwiftDataBankRepository, line: UInt = #line
    ) async {
        do {
            try await repository.addTransaction(new)
            XCTFail("Aceitou \(new)", line: line)
        } catch { XCTAssertEqual(error as? BankError, expected, line: line) }
    }
}
