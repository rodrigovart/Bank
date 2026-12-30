import XCTest
@testable import Bank

@MainActor
final class BillViewModelTests: XCTestCase {
    private let bills = BillRepositoryStub()
    private let bank = BankRepositoryStub()
    private let options = NewTransactionRepositoryStub()

    // MARK: - Lista

    func testTheListFollowsTheRepository() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let viewModel = BillsViewModel(bank: repository, repository: repository)
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }
        try await waitUntil { viewModel.bills != nil }

        let rent = try XCTUnwrap(viewModel.bills?.pending.first { $0.bill.name == "Aluguel" })
        let error = await viewModel.setPaid(true, rent)
        XCTAssertNil(error)
        try await waitUntil { viewModel.bills?.paid.contains { $0.bill.name == "Aluguel" } == true }

        XCTAssertNotNil(viewModel.suggestion)
        _ = await viewModel.acceptSuggestion()
        try await waitUntil { viewModel.suggestion == nil }
    }

    func testADoubleTapPaysOnce() async throws {
        let item = try await loadedItem()
        bills.delay = .milliseconds(50)
        let viewModel = BillsViewModel(bank: bank, repository: bills)
        async let first = viewModel.setPaid(true, item)
        async let second = viewModel.setPaid(true, item)
        _ = await (first, second)
        XCTAssertEqual(bills.payments, [true])
    }

    func testAFailureIsTold() async throws {
        let item = try await loadedItem()
        let viewModel = BillsViewModel(bank: bank, repository: bills)
        bills.error = BankError.billPaidByName
        let message = await viewModel.setPaid(false, item)
        XCTAssertEqual(message, BankError.billPaidByName.localizedDescription)
        XCTAssertFalse(viewModel.isWorking)
        await viewModel.load()
        XCTAssertNotNil(viewModel.errorMessage)
    }

    func testTheSuggestionCanBeDeclined() async {
        bills.suggestion = BillSuggestion(monthCount: 3, bill: .sample("Nuvem", 9))
        let viewModel = BillsViewModel(bank: bank, repository: bills)
        await viewModel.load()
        _ = await viewModel.declineSuggestion()
        XCTAssertEqual(bills.dismissedNames, ["Nuvem"])
        XCTAssertEqual(bills.added, [])
    }

    private func loadedItem() async throws -> MonthBill {
        bills.bills = [.sample()]
        let viewModel = BillsViewModel(bank: bank, repository: bills)
        await viewModel.load()
        return try XCTUnwrap(viewModel.bills?.pending.first)
    }

    // MARK: - Editor

    func testANewBillStartsWithTheFirstAccount() async {
        let viewModel = makeEditor()
        await viewModel.load()
        XCTAssertTrue(viewModel.isNew)
        XCTAssertEqual(viewModel.sourceID, NewTransactionRepositoryStub.bank.id)
        viewModel.name = "Condomínio"
        viewModel.amount = 420
        viewModel.dueDay = 5
        viewModel.sourceID = NewTransactionRepositoryStub.card.id
        let result = await viewModel.save()
        XCTAssertEqual(result, .saved)
        let added = bills.added.first
        XCTAssertEqual(added?.name, "Condomínio")
        XCTAssertEqual(added?.dueDay, 5)
        XCTAssertEqual(added?.category, .utilities)
        XCTAssertEqual(added?.source, NewTransactionRepositoryStub.card)
    }

    func testEditingKeepsTheSameBill() async {
        let bill = RecurringBill.sample(varies: true, source: NewTransactionRepositoryStub.card)
        let viewModel = makeEditor(bill)
        await viewModel.load()
        viewModel.amount = 455
        _ = await viewModel.save()
        var expected = bill
        expected.amount = 455
        XCTAssertEqual(bills.updated, [expected])
        XCTAssertEqual(bills.added, [])

        let result = await viewModel.delete()
        XCTAssertEqual(result, .deleted)
        XCTAssertEqual(bills.deletions, [bill.id])
    }

    func testEveryMissingFieldIsShownAtOnce() async {
        let viewModel = makeEditor()
        await viewModel.load()
        let result = await viewModel.save()
        XCTAssertEqual(result, .invalid)
        XCTAssertNotNil(viewModel.nameError)
        XCTAssertNotNil(viewModel.amountError)
        viewModel.name = "Condomínio"
        viewModel.amount = 1
        XCTAssertNil(viewModel.nameError)
        XCTAssertNil(viewModel.amountError)
        XCTAssertEqual(bills.added, [])
    }

    func testARepeatedNameIsShownInTheField() async {
        let viewModel = makeEditor(.sample())
        await viewModel.load()
        bills.error = BankError.duplicateBillName
        let result = await viewModel.save()
        XCTAssertEqual(result, .invalid)
        XCTAssertEqual(viewModel.nameError, BankError.duplicateBillName.localizedDescription)
    }

    func testADoubleTapSavesOnce() async {
        let viewModel = makeEditor(.sample())
        await viewModel.load()
        bills.delay = .milliseconds(50)
        async let first = viewModel.save()
        async let second = viewModel.save()
        _ = await (first, second)
        XCTAssertEqual(bills.updated.count, 1)
    }

    private func makeEditor(_ bill: RecurringBill? = nil) -> BillEditorViewModel {
        BillEditorViewModel(bill: bill, repository: bills, options: options)
    }

    // MARK: - Orçamento

    func testTheBudgetFollowsALimitChange() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let viewModel = BudgetViewModel(
            repository: LocalBudgetRepository(bank: repository, categories: repository, bills: repository)
        )
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }
        try await waitUntil { viewModel.budget != nil }
        let before = try XCTUnwrap(viewModel.budget)

        var groceries = TransactionCategory.groceries
        groceries.monthlyLimit = 1_000
        try await repository.updateCategory(groceries)
        try await waitUntil { viewModel.budget?.limit == before.limit + 100 }
        XCTAssertEqual(viewModel.budget?.free, before.free + 100)
    }

    func testTheBudgetTellsAFailureAndRecovers() async {
        let viewModel = BudgetViewModel(
            repository: LocalBudgetRepository(bank: bank, categories: CategoryRepositoryStub(), bills: bills)
        )
        bills.error = BankError.unavailable
        await viewModel.load()
        XCTAssertNotNil(viewModel.errorMessage)
        bills.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.budget)
    }

    /// A lista e a tela da categoria leem em separado: os dois precisam dar o mesmo número.
    func testTheCategoryShowsWhereItsSpendingComesFrom() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let budgets = LocalBudgetRepository(bank: repository, categories: repository, bills: repository)
        let budget = try await budgets.fetchBudget()
        let lines = budget.nearLimit + budget.onTrack + budget.withoutLimit + budget.unused
        let line = try XCTUnwrap(lines.first { $0.spent > 0 })

        let viewModel = CategoryBudgetViewModel(id: line.id, repository: budgets)
        await viewModel.load()
        XCTAssertEqual(viewModel.detail?.line, line)
        XCTAssertEqual(viewModel.detail?.transactions.reduce(0) { $0 + $1.amount }, line.spent)

        let removed = CategoryBudgetViewModel(id: "nao-existe", repository: budgets)
        await removed.load()
        XCTAssertNil(removed.detail)
        XCTAssertEqual(removed.errorMessage, BankError.categoryNotFound.errorDescription)
    }

    /// Sem rede, o que já foi lido continua na tela, e ela tem o que avisar.
    func testAFailedRefreshKeepsTheCategoryOnScreen() async {
        let budgets = LocalBudgetRepository(bank: bank, categories: CategoryRepositoryStub(), bills: bills)
        let viewModel = CategoryBudgetViewModel(id: TransactionCategory.groceries.id, repository: budgets)
        await viewModel.load()
        XCTAssertNotNil(viewModel.detail)

        bills.error = BankError.unavailable
        await viewModel.load()
        XCTAssertNotNil(viewModel.detail)
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
    }
}
