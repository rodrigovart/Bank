import XCTest
@testable import Bank

/// O que chega do banco, no repositório real, em memória.
final class ImportTransactionsTests: XCTestCase {
    private let bank = SeedData.account.source
    private let horizonte = SeedData.secondAccount.source

    private func makeRepository() throws -> SwiftDataBankRepository {
        SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    private func make(
        _ id: String, _ title: String, _ amount: Decimal = 77, _ kind: TransactionKind = .expense, _ source: TransactionSource? = nil,
        isPending: Bool = false, categoryID: String? = nil, date: Date = Date()
    ) -> ImportedTransaction {
        ImportedTransaction(
            externalID: id, title: title, amount: amount, kind: kind, date: date, source: source ?? bank,
            isPending: isPending, categoryID: categoryID
        )
    }

    func testReceivingTheSameTransactionsAgainChangesNothing() async throws {
        let repository = try makeRepository()
        let batch = [make("1", "Café"), make("2", "Café")]
        try await repository.importTransactions(batch)
        let before = try await repository.fetchTransactions()
        XCTAssertEqual(before.filter { $0.title == "Café" }.count, 2, "Duas compras iguais no mesmo dia são duas compras")

        try await repository.importTransactions(batch)
        let after = try await repository.fetchTransactions()
        XCTAssertEqual(Set(after.map(\.id)), Set(before.map(\.id)))
        XCTAssertEqual(after.count, before.count)
    }

    /// Cada banco numera os seus: um não pode apagar o lançamento do outro.
    func testTheSameIdentifierInTwoAccountsIsTwoTransactions() async throws {
        let repository = try makeRepository()
        try await repository.importTransactions([make("1", "Café")])
        try await repository.importTransactions([make("1", "Cinema", 30, .expense, horizonte), make("1", "Livro", 40, .expense, SeedData.cards[0].source)])
        for (title, source) in [("Café", bank), ("Cinema", horizonte), ("Livro", SeedData.cards[0].source)] {
            let transaction = try await find(title, in: repository)
            XCTAssertEqual(transaction.source, source)
        }
    }

    func testTheBankCorrectsWhatIsItsAndKeepsWhatThePersonChose() async throws {
        let repository = try makeRepository()
        try await repository.importTransactions([make("1", "PADARIA", 10, isPending: true, categoryID: "restaurants")])
        let pending = try await find("PADARIA", in: repository)
        XCTAssertEqual(pending.category, .restaurants)
        let edit = TransactionEdit(categoryID: "gifts", countsInTotals: false, placeRule: .keep)
        try await repository.updateTransaction(id: pending.id, with: edit)

        try await repository.importTransactions([make("1", "Padaria Aurora", 12, categoryID: "restaurants")])
        let confirmed = try await find("Padaria Aurora", in: repository)
        XCTAssertEqual(confirmed.id, pending.id)
        XCTAssertEqual(confirmed.amount, 12)
        XCTAssertFalse(confirmed.isPending)
        XCTAssertEqual(confirmed.category, .gifts)
        XCTAssertFalse(confirmed.countsInTotals)
    }

    func testTheRuleOfThePlaceWinsOverTheGuess() async throws {
        let repository = try makeRepository()
        try await repository.importTransactions([make("1", "Livraria")])
        let first = try await find("Livraria", in: repository)
        XCTAssertEqual(first.category, .other)
        try await repository.updateTransaction(id: first.id, with: TransactionEdit(categoryID: "education", countsInTotals: true, placeRule: .set))

        try await repository.importTransactions([make("2", "LIVRARIA", categoryID: "gifts")])
        let second = try await find("LIVRARIA", in: repository)
        XCTAssertEqual(second.category, .education)
    }

    /// Cada banco responde em um momento: os dois lados quase nunca chegam juntos.
    func testATransferIsRecognizedEvenWhenTheOtherSideArrivesLater() async throws {
        let repository = try makeRepository()
        try await repository.importTransactions([make("1", "TED para Horizonte")])
        let alone = try await find("TED para Horizonte", in: repository)
        XCTAssertTrue(alone.countsInTotals)

        try await repository.importTransactions([make("2", "TED recebida", 77, .income, horizonte)])
        for title in ["TED para Horizonte", "TED recebida"] {
            let side = try await find(title, in: repository)
            XCTAssertEqual(side.purpose, .ownTransfer)
            XCTAssertFalse(side.countsInTotals)
        }
    }

    /// Os dois lados voltam a contar: um deles fora das somas esconderia dinheiro.
    func testACorrectedAmountUndoesTheTransfer() async throws {
        let repository = try makeRepository()
        try await repository.importTransactions([make("1", "TED para Horizonte"), make("2", "TED recebida", 77, .income, horizonte)])
        try await repository.importTransactions([make("1", "TED para Horizonte", 78)])
        for title in ["TED para Horizonte", "TED recebida"] {
            let side = try await find(title, in: repository)
            XCTAssertEqual(side.purpose, .regular, title)
        }
    }

    func testACorrectedDateUndoesTheTransfer() async throws {
        let repository = try makeRepository()
        let sent = make("1", "TED para Horizonte", date: Date().addingTimeInterval(-10 * 86_400))
        try await repository.importTransactions([sent, make("2", "TED recebida", 77, .income, horizonte, date: sent.date)])
        try await repository.importTransactions([make("2", "TED recebida", 77, .income, horizonte)])
        for title in ["TED para Horizonte", "TED recebida"] {
            let side = try await find(title, in: repository)
            XCTAssertEqual(side.purpose, .regular, title)
        }
    }

    /// Um envio de hoje não pode desfazer o par que está perto do limite dos dias refeitos.
    func testANewTransactionKeepsTheOldPairs() async throws {
        let repository = try makeRepository()
        let day: TimeInterval = 86_400
        let edge = Date().addingTimeInterval(-PurposeRecognizer.longestGap + 60)
        try await repository.importTransactions([
            make("1", "TED para Horizonte", date: edge.addingTimeInterval(-day / 2)),
            make("2", "TED recebida", 77, .income, horizonte, date: edge),
        ])
        try await repository.importTransactions([make("3", "Café")])
        for title in ["TED para Horizonte", "TED recebida"] {
            let side = try await find(title, in: repository)
            XCTAssertEqual(side.purpose, .ownTransfer, title)
        }
    }

    func testAnInvalidAmountSavesNothing() async throws {
        let repository = try makeRepository()
        let before = try await repository.fetchTransactions()
        do {
            try await repository.importTransactions([make("1", "Café"), make("2", "Zero", 0)])
            XCTFail("O valor é inválido")
        } catch { XCTAssertEqual(error as? BankError, .invalidAmount) }
        let after = try await repository.fetchTransactions()
        XCTAssertEqual(after, before)
    }

    func testTheScreensAreWarned() async throws {
        let repository = try makeRepository()
        var changes = repository.changes().makeAsyncIterator()
        try await repository.importTransactions([make("1", "Café")])
        let change: Void? = await changes.next()
        XCTAssertNotNil(change)
    }

    private func find(_ title: String, in repository: SwiftDataBankRepository) async throws -> Transaction {
        let transactions = try await repository.fetchTransactions()
        return try XCTUnwrap(transactions.first { $0.title == title })
    }
}
