import BankCore
import BankTestSupport
import XCTest
@testable import BankSample

/// Os dados de exemplo respondem como o servidor responderia ao que as telas deixam fazer.
@MainActor
final class SampleRepositoryTests: XCTestCase {
    private let repository = SampleRepository()

    // MARK: - Lançamentos

    func testAManualEntryCanBeAddedOnceAndDeleted() async throws {
        let before = try await expense()
        var changes = repository.changes().makeAsyncIterator()
        let new = NewTransaction.sample("  Feira   do bairro ", 45)
        try await repository.addTransaction(new)
        try await repository.addTransaction(new)
        let change: Void? = await changes.next()
        XCTAssertNotNil(change)
        let after = try await expense()
        XCTAssertEqual(after, before + 45)
        let detail = try await repository.fetchTransactionDetail(id: new.id)
        XCTAssertEqual(detail.transaction.title, "Feira do bairro")

        try await repository.deleteTransaction(id: new.id)
        let deleted = try await expense()
        XCTAssertEqual(deleted, before)
        await assertRefused(.transactionNotFound) { try await self.repository.deleteTransaction(id: new.id) }
        let purchase = try await find("Padaria")
        await assertRefused(.requiredTransaction) { try await self.repository.deleteTransaction(id: purchase.id) }
    }

    func testTheChoiceOfThePersonChangesTheTransactionAndThePlace() async throws {
        let bakery = try await find("Padaria")
        let edit = TransactionEdit(categoryID: "gifts", countsInTotals: false, placeRule: .set)
        try await repository.updateTransaction(id: bakery.id, with: edit)
        let detail = try await repository.fetchTransactionDetail(id: bakery.id)
        XCTAssertEqual(detail.transaction.category, .gifts)
        XCTAssertFalse(detail.transaction.countsInTotals)
        XCTAssertEqual(detail.placeCategoryID, "gifts")
        let options = try await repository.fetchNewTransactionOptions()
        XCTAssertEqual(options.categoryIDsByPlace, ["padaria": "gifts"])
        XCTAssertEqual(options.sources.map(\.name), ["Dinheiro", "Bank", "Banco Horizonte", "Cartão Bank"])
    }

    func testBillsOfTheCardAndTransfersStayOutOfTheTotals() async throws {
        for title in ["Pagamento da fatura", "Transferência para o Banco Horizonte", "Transferência do Bank"] {
            let transaction = try await find(title)
            XCTAssertFalse(transaction.countsInTotals, title)
        }
    }

    // MARK: - Categorias

    func testDeletingACategoryMovesWhatUsesIt() async throws {
        let bakery = try await find("Padaria")
        let edit = TransactionEdit(categoryID: "restaurants", countsInTotals: true, placeRule: .set)
        try await repository.updateTransaction(id: bakery.id, with: edit)
        let deletion = try await repository.fetchDeletion(ofCategory: "restaurants")
        XCTAssertGreaterThan(deletion.transactionCount, 1)
        XCTAssertFalse(deletion.destinations.contains(.restaurants))

        try await repository.deleteCategory(id: "restaurants", movingTransactionsTo: "groceries")
        let detail = try await repository.fetchTransactionDetail(id: bakery.id)
        XCTAssertEqual(detail.transaction.category, .groceries)
        XCTAssertEqual(detail.placeCategoryID, "groceries")
        XCTAssertFalse(detail.categories.contains(.restaurants))

        try await repository.deleteCategory(id: "rent", movingTransactionsTo: "utilities")
        let rent = try await bill("Aluguel")
        XCTAssertEqual(rent.bill.category, .utilities)
        await assertRefused(.requiredCategory) {
            try await self.repository.deleteCategory(id: "other", movingTransactionsTo: "groceries")
        }
    }

    func testARenamedCategoryChangesEverywhereAndNamesDoNotRepeat() async throws {
        var category = TransactionCategory.restaurants
        category.name = " Comida  fora "
        try await repository.updateCategory(category)
        let bakery = try await find("Padaria")
        XCTAssertEqual(bakery.category.name, "Comida fora")

        category.name = "saude"
        await assertRefused(.duplicateCategoryName) { [category] in try await self.repository.updateCategory(category) }
        let unchanged = try await find("Padaria")
        XCTAssertEqual(unchanged.category.name, "Comida fora")
    }

    // MARK: - Contas fixas

    func testTwoTapsAtOnceAddOneExpense() async throws {
        let course = try await bill("Curso de inglês")
        let before = try await expense()
        let repository = repository
        async let first: Void = repository.setBill(id: course.id, isPaid: true)
        async let second: Void = repository.setBill(id: course.id, isPaid: true)
        _ = try await (first, second)
        let paid = try await expense()
        XCTAssertEqual(paid, before + 180)

        // O lançamento que o app fez acompanha a conta.
        var bill = course.bill
        bill.amount = 200
        try await repository.updateBill(bill)
        let changed = try await expense()
        XCTAssertEqual(changed, before + 200)

        try await repository.setBill(id: course.id, isPaid: false)
        let undone = try await expense()
        XCTAssertEqual(undone, before)
    }

    func testAnExpenseWithTheSameNamePaysTheBill() async throws {
        let bill = RecurringBill.sample("Condomínio", 420)
        let new = NewTransaction.sample("CONDOMINIO", 431)
        try await repository.addTransaction(new)
        try await repository.addBill(RecurringBill(
            id: bill.id, name: bill.name, amount: bill.amount, amountVaries: false, dueDay: 5, category: .utilities, source: .cash
        ))
        let paid = try await self.bill("Condomínio")
        XCTAssertEqual(paid.payment?.amount, 431)
        await assertRefused(.billPaidByName) { try await self.repository.setBill(id: bill.id, isPaid: false) }

        try await repository.deleteTransaction(id: new.id)
        let pending = try await self.bill("Condomínio")
        XCTAssertFalse(pending.isPaid)
    }

    func testARepeatingEntryCreatesAPaidBill() async throws {
        let sample = NewTransaction.sample("Jardineiro", 90)
        try await repository.addTransaction(NewTransaction(
            title: sample.title, amount: sample.amount, kind: .expense, categoryID: sample.categoryID,
            sourceID: sample.sourceID, date: sample.date, repeatsMonthly: true
        ))
        let gardener = try await bill("Jardineiro")
        XCTAssertTrue(gardener.isPaid)
        try await repository.deleteBill(id: gardener.id)
        let transaction = try await find("Jardineiro")
        XCTAssertNil(transaction.billID, "O gasto continua no Extrato")
    }

    func testTheSuggestionLeavesWhenAnswered() async throws {
        let overview = try await repository.fetchBillsOverview()
        let suggestion = try XCTUnwrap(overview.suggestion)
        try await repository.dismissBillSuggestion(name: suggestion.bill.name)
        let dismissed = try await repository.fetchBillsOverview()
        XCTAssertNil(dismissed.suggestion)

        let other = SampleRepository()
        try await other.addBill(suggestion.bill)
        let accepted = try await other.fetchBillsOverview()
        XCTAssertNil(accepted.suggestion)
        XCTAssertEqual(accepted.bills.count, overview.bills.count + 1)
    }

    // MARK: - Apoio

    private func expense() async throws -> Decimal {
        try await repository.fetchHome().summary?.expense ?? 0
    }

    private func find(_ title: String) async throws -> Transaction {
        let found = try await repository.searchTransactions(title).transactions
        return try XCTUnwrap(found.first { $0.title == title }, title)
    }

    private func bill(_ name: String) async throws -> MonthBill {
        let bills = try await repository.fetchBillsOverview().bills
        return try XCTUnwrap((bills.pending + bills.paid).first { $0.bill.name == name }, name)
    }

    private func assertRefused(_ expected: BankError, line: UInt = #line, _ action: () async throws -> Void) async {
        do {
            try await action()
            XCTFail("Aceitou", line: line)
        } catch { XCTAssertEqual(error as? BankError, expected, line: line) }
    }
}
