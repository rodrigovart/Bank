import XCTest
@testable import Bank

/// As contas fixas no repositório real, em memória.
final class BillRepositoryTests: XCTestCase {
    private var repository: SwiftDataBankRepository!
    private let main = SeedData.account.source

    override func setUpWithError() throws {
        repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
    }

    // MARK: - Marcar

    func testPayingAddsTheExpenseAndUndoingRemovesIt() async throws {
        let bill = RecurringBill.sample(source: main)
        try await repository.addBill(bill)
        let balance = try await repository.fetchAccount().balance
        let before = try await repository.fetchTransactions()

        try await repository.setBill(id: bill.id, isPaid: true)
        // Repetir não lança de novo.
        try await repository.setBill(id: bill.id, isPaid: true)

        let payment = try await onlyPayment(of: bill)
        XCTAssertEqual(payment.title, "Condomínio")
        XCTAssertEqual(payment.amount, 420)
        XCTAssertEqual(payment.category, .rent)
        XCTAssertEqual(payment.source, main)
        XCTAssertTrue(payment.isManual)
        XCTAssertTrue(payment.countsInTotals)
        let balanceAfter = try await repository.fetchAccount().balance
        XCTAssertEqual(balanceAfter, balance, "Só o banco muda o saldo")

        try await repository.setBill(id: bill.id, isPaid: false)
        let after = try await repository.fetchTransactions()
        XCTAssertEqual(after, before)
    }

    func testTwoTapsAtOnceAddOneExpense() async throws {
        let bill = RecurringBill.sample()
        try await repository.addBill(bill)
        let repository = try XCTUnwrap(repository)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<10 { group.addTask { try await repository.setBill(id: bill.id, isPaid: true) } }
            try await group.waitForAll()
        }
        _ = try await onlyPayment(of: bill)
    }

    /// O banco escreve "DEB AUT 0231", e a pessoa diz que a internet está paga: lançar outro dobraria o gasto.
    func testPayingUsesTheExpenseThatIsAlreadyThere() async throws {
        let bill = RecurringBill.sample(source: main)
        try await repository.addBill(bill)
        try await repository.importTransactions([imported("DEB AUT 0231", 420)])
        try await repository.setBill(id: bill.id, isPaid: true)
        let payment = try await onlyPayment(of: bill)
        XCTAssertEqual(payment.title, "DEB AUT 0231")

        try await repository.setBill(id: bill.id, isPaid: false)
        let after = try await repository.fetchTransactions().first { $0.id == payment.id }
        XCTAssertNotNil(after, "O que veio do banco continua no Extrato")
        XCTAssertNil(after?.billID)
    }

    /// O aluguel sairia do que falta pagar sem entrar nos gastos, e o orçamento mostraria dinheiro que não existe.
    func testATransferOfTheSameAmountDoesNotPayTheBill() async throws {
        let bill = RecurringBill.sample(source: main)
        try await repository.addBill(bill)
        try await repository.importTransactions([
            imported("Transferência para o Banco Horizonte", 420, id: "1"),
            ImportedTransaction(
                externalID: "2", title: "Transferência do Bank", amount: 420, kind: .income, date: Date(),
                source: SeedData.secondAccount.source
            ),
            imported("Presente", 420, id: "3"),
        ])
        let gift = try await repository.fetchTransactions().first { $0.title == "Presente" }
        try await repository.updateTransaction(
            id: try XCTUnwrap(gift).id, with: TransactionEdit(categoryID: "gifts", countsInTotals: false, placeRule: .keep)
        )

        try await repository.setBill(id: bill.id, isPaid: true)
        // Outra leitura do banco também não troca o pagamento.
        try await repository.importTransactions([imported("Café", 5, id: "4")])

        let payment = try await onlyPayment(of: bill)
        XCTAssertEqual(payment.title, "Condomínio")
        XCTAssertTrue(payment.countsInTotals)
    }

    // MARK: - Reconhecer

    func testTheBankPaymentIsRecognizedByName() async throws {
        let bill = RecurringBill.sample(source: main)
        try await repository.addBill(bill)
        for _ in 0..<2 { try await repository.importTransactions([imported("CONDOMINIO", 420)]) }
        let payment = try await onlyPayment(of: bill)
        XCTAssertEqual(payment.category, .rent, "Entra na categoria que a pessoa deu à conta")

        do {
            try await repository.setBill(id: bill.id, isPaid: false)
            XCTFail("O nome igual marcaria de novo")
        } catch { XCTAssertEqual(error as? BankError, .billPaidByName) }
    }

    func testTheBankPaymentReplacesTheOneThePersonMarked() async throws {
        for (id, name, title, amount) in [("1", "Condomínio", "Condomínio", Decimal(431)), ("2", "Garagem", "DEB AUT 0231", 420)] {
            let bill = RecurringBill.sample(name, source: main)
            try await repository.addBill(bill)
            try await repository.setBill(id: bill.id, isPaid: true)
            try await repository.importTransactions([imported(title, amount, id: id)])
            let payment = try await onlyPayment(of: bill)
            XCTAssertEqual(payment.title, title)
            XCTAssertFalse(payment.isManual)
            let manual = try await repository.fetchTransactions().filter(\.isManual)
            XCTAssertEqual(manual, [], "O lançado por um toque some")
            try await repository.deleteBill(id: bill.id)
        }
    }

    func testOnlyOneExpenseOfTheMonthPaysTheBill() async throws {
        let bill = RecurringBill.sample(source: main)
        try await repository.importTransactions([imported("Condomínio", 420, id: "1"), imported("Condomínio", 50, id: "2")])
        try await repository.addBill(bill)
        _ = try await onlyPayment(of: bill)
    }

    func testAVaryingBillExpectsTheLatestPayment() async throws {
        let varying = RecurringBill.sample("Água", 80, varies: true, source: main)
        let fixed = RecurringBill.sample(source: main)
        for bill in [varying, fixed] { try await repository.addBill(bill) }
        let lastMonth = CalendarMonth(containing: Date()).previous.start
        try await repository.importTransactions([
            imported("Água", 95, id: "1"), imported("Condomínio", 500, id: "2"),
        ])
        // Um mês mais antigo que chega depois não muda a previsão.
        try await repository.importTransactions([imported("Água", 60, id: "3", date: lastMonth)])
        let bills = try await repository.fetchBills()
        XCTAssertEqual(bills.first { $0.id == varying.id }?.amount, 95)
        XCTAssertEqual(bills.first { $0.id == fixed.id }?.amount, 420)
    }

    func testDeletingThePaymentOpensTheBillAgain() async throws {
        let bill = RecurringBill.sample()
        try await repository.addBill(bill)
        try await repository.setBill(id: bill.id, isPaid: true)
        let payment = try await onlyPayment(of: bill)
        try await repository.deleteTransaction(id: payment.id)
        let payments = try await payments(of: bill)
        XCTAssertEqual(payments, [])
    }

    // MARK: - Editar

    func testEditingChangesTheExpenseTheAppAdded() async throws {
        var bill = RecurringBill.sample()
        try await repository.addBill(bill)
        try await repository.setBill(id: bill.id, isPaid: true)
        bill.name = "  Condomínio   novo "
        bill.amount = 455
        bill.category = .utilities
        try await repository.updateBill(bill)
        let payment = try await onlyPayment(of: bill)
        XCTAssertEqual(payment.title, "Condomínio novo")
        XCTAssertEqual(payment.amount, 455)
        XCTAssertEqual(payment.category, .utilities)
    }

    func testDeletingKeepsTheExpenses() async throws {
        let bill = RecurringBill.sample()
        try await repository.addBill(bill)
        try await repository.setBill(id: bill.id, isPaid: true)
        let payment = try await onlyPayment(of: bill)
        try await repository.deleteBill(id: bill.id)
        let bills = try await repository.fetchBills()
        XCTAssertFalse(bills.contains { $0.id == bill.id })
        let kept = try await repository.fetchTransactions().first { $0.id == payment.id }
        XCTAssertNotNil(kept)
        XCTAssertNil(kept?.billID)
    }

    func testInvalidBillsAreRefused() async throws {
        let bill = RecurringBill.sample()
        try await repository.addBill(bill)
        let missing = TransactionCategory(id: "não existe", name: "X", symbol: .pets)
        let gone = TransactionSource(id: UUID(), kind: .account, institution: "Sumiu")
        for (invalid, expected) in [
            (RecurringBill.sample(" "), BankError.emptyBillName), (.sample("Outra", 0), .invalidAmount),
            (.sample("Outra", 0.004), .invalidAmount), (.sample("Outra", day: 0), .invalidDueDay),
            (.sample("Outra", day: 32), .invalidDueDay), (.sample("Outra", category: missing), .categoryNotFound),
            (.sample("Outra", source: gone), .sourceNotFound), (.sample("Outra", source: nil), .sourceNotFound),
            (.sample("CONDOMINIO"), .duplicateBillName),
        ] {
            do {
                try await repository.addBill(invalid)
                XCTFail("Aceitou \(invalid)")
            } catch { XCTAssertEqual(error as? BankError, expected) }
        }
        // O próprio nome não é uma repetição.
        try await repository.updateBill(bill)
    }

    func testDeletingACategoryMovesItsBills() async throws {
        let bill = RecurringBill.sample(category: .gifts)
        try await repository.addBill(bill)
        try await repository.deleteCategory(id: "gifts", movingTransactionsTo: "health")
        let moved = try await repository.fetchBills().first { $0.id == bill.id }
        XCTAssertEqual(moved?.category, .health)
    }

    // MARK: - Repete todo mês

    func testARepeatingEntryCreatesAPaidBill() async throws {
        let new = NewTransaction(
            title: "Condomínio", amount: 420, kind: .expense, categoryID: "rent", sourceID: TransactionSource.cash.id,
            date: Date(), repeatsMonthly: true
        )
        for _ in 0..<2 { try await repository.addTransaction(new) }
        let bills = try await repository.fetchBills().filter { $0.name == "Condomínio" }
        XCTAssertEqual(bills.count, 1)
        let bill = try XCTUnwrap(bills.first)
        XCTAssertEqual(bill.amount, 420)
        XCTAssertEqual(bill.category, .rent)
        XCTAssertEqual(bill.source, .cash)
        XCTAssertEqual(bill.dueDay, Calendar.current.component(.day, from: Date()))
        _ = try await onlyPayment(of: bill)
    }

    // MARK: - Sugestão

    func testTheSuggestionCanBeAcceptedOrDismissed() async throws {
        let first = try await repository.fetchBillSuggestion()
        let suggestion = try XCTUnwrap(first)
        XCTAssertEqual(suggestion.bill.name, "Armazenamento na nuvem")
        XCTAssertEqual(suggestion.monthCount, 3)

        try await repository.addBill(suggestion.bill)
        let afterAdding = try await repository.fetchBillSuggestion()
        XCTAssertNil(afterAdding)

        try await repository.deleteBill(id: suggestion.bill.id)
        let afterDeleting = try await repository.fetchBillSuggestion()
        XCTAssertNil(afterDeleting, "Quem apagou a conta já respondeu")
    }

    func testADismissedSuggestionDoesNotComeBack() async throws {
        try await repository.dismissBillSuggestion(name: "ARMAZENAMENTO  na nuvem")
        let suggestion = try await repository.fetchBillSuggestion()
        XCTAssertNil(suggestion)
    }

    // MARK: - Apoio

    private func imported(
        _ title: String, _ amount: Decimal, id: String = "1", date: Date = Date()
    ) -> ImportedTransaction {
        ImportedTransaction(externalID: id, title: title, amount: amount, kind: .expense, date: date, source: main)
    }

    private func payments(of bill: RecurringBill) async throws -> [Transaction] {
        try await repository.fetchTransactions().filter { $0.billID == bill.id }
    }

    private func onlyPayment(of bill: RecurringBill, line: UInt = #line) async throws -> Transaction {
        let payments = try await payments(of: bill)
        XCTAssertEqual(payments.count, 1, line: line)
        return try XCTUnwrap(payments.first, line: line)
    }
}
