import BankCore
import BankTestSupport
import XCTest
@testable import BankTransactions

@MainActor
final class NewTransactionViewModelTests: XCTestCase {
    private let repository = NewTransactionRepositoryStub()
    private let now = Date()

    private func makeLoaded() async -> NewTransactionViewModel {
        let now = now
        let viewModel = NewTransactionViewModel(repository: repository, now: { now })
        await viewModel.load()
        return viewModel
    }

    func testACashExpenseOfTodayNeedsOnlyTheAmountAndTheName() async throws {
        let viewModel = await makeLoaded()
        viewModel.amount = 45
        viewModel.title = "Feira do bairro"
        XCTAssertEqual(viewModel.dayTitle, "Hoje")

        let result = await viewModel.save()

        XCTAssertEqual(result, .saved)
        let added = try XCTUnwrap(repository.added.first)
        XCTAssertEqual(repository.added, [NewTransaction(
            id: added.id, title: "Feira do bairro", amount: 45, kind: .expense, categoryID: "other", sourceID: TransactionSource.cash.id, date: now
        )])
    }

    func testBothErrorsAppearAtOnceAndLeaveAsThePersonFixesThem() async {
        let viewModel = await makeLoaded()
        let result = await viewModel.save()
        XCTAssertEqual(result, .invalid)
        XCTAssertEqual(viewModel.amountError, BankError.invalidAmount.errorDescription)
        XCTAssertEqual(viewModel.titleError, BankError.emptyTransactionTitle.errorDescription)
        XCTAssertTrue(repository.added.isEmpty)

        viewModel.amount = 1
        viewModel.title = "Café"
        XCTAssertNil(viewModel.amountError)
        XCTAssertNil(viewModel.titleError)
    }

    func testThePlaceSuggestsTheCategoryUntilThePersonChooses() async {
        repository.categoryIDsByPlace = [TransactionPlace.key(for: "Feira"): "groceries"]
        let viewModel = await makeLoaded()
        XCTAssertEqual(viewModel.categoryID, "other")
        viewModel.title = " FEIRA "
        XCTAssertEqual(viewModel.categoryID, "groceries")
        viewModel.categoryID = "gifts"
        viewModel.title = "Feira"
        XCTAssertEqual(viewModel.categoryID, "gifts")
    }

    func testIncomeDoesNotGoToACard() async {
        let viewModel = await makeLoaded()
        viewModel.sourceID = NewTransactionRepositoryStub.card.id
        XCTAssertEqual(viewModel.sourceID, NewTransactionRepositoryStub.card.id)
        viewModel.kind = .income
        XCTAssertEqual(viewModel.sources, [.cash, NewTransactionRepositoryStub.bank])
        XCTAssertEqual(viewModel.sourceID, TransactionSource.cash.id)
    }

    func testOnlyAnExpenseRepeatsEveryMonth() async {
        let viewModel = NewTransactionViewModel(repository: repository)
        await viewModel.load()
        viewModel.title = "Condomínio"
        viewModel.amount = 420
        viewModel.repeatsMonthly = true
        _ = await viewModel.save()
        viewModel.kind = .income
        _ = await viewModel.save()
        XCTAssertEqual(repository.added.map(\.repeatsMonthly), [true, false], "Em uma entrada, a escolha está escondida")
    }

    func testAnotherDayKeepsTheOrderOfTheStatement() async throws {
        let viewModel = await makeLoaded()
        viewModel.dayOffset = -1
        XCTAssertEqual(viewModel.dayTitle, "Ontem")
        XCTAssertEqual(viewModel.date, Calendar.current.date(byAdding: .day, value: -1, to: now))
    }

    func testDoubleTapSavesOnce() async {
        let viewModel = await makeLoaded()
        viewModel.amount = 45
        viewModel.title = "Feira"
        repository.delay = .milliseconds(20)

        async let first = viewModel.save()
        async let second = viewModel.save()
        let results = await [first, second]

        XCTAssertEqual(results.compactMap { $0 }, [.saved])
        XCTAssertEqual(repository.added.count, 1)
    }

    func testAFailureIsToldAndKeepsWhatWasTyped() async {
        let viewModel = await makeLoaded()
        viewModel.amount = 45
        viewModel.title = "Feira"
        repository.error = BankError.sourceNotFound
        let result = await viewModel.save()
        XCTAssertEqual(result, .failed(BankError.sourceNotFound.localizedDescription))
        XCTAssertEqual(viewModel.title, "Feira")
        XCTAssertFalse(viewModel.isSaving)
    }

    /// A resposta pode se perder depois de gravar: com o mesmo `id`, o servidor sabe que é o mesmo pedido.
    func testTryingAgainAfterAFailureIsTheSameTransaction() async {
        let viewModel = await makeLoaded()
        viewModel.amount = 45
        viewModel.title = "Feira"
        repository.error = BankError.unavailable
        _ = await viewModel.save()
        repository.error = nil
        _ = await viewModel.save()
        _ = await viewModel.save()
        XCTAssertEqual(repository.attempts.count, 3)
        XCTAssertEqual(repository.attempts[0].id, repository.attempts[1].id)
        XCTAssertNotEqual(repository.attempts[1].id, repository.attempts[2].id, "Depois de salvo, é outro lançamento")
    }

    func testTheOptionsCanBeLoadedAgainAfterAFailure() async {
        repository.error = BankError.unavailable
        let viewModel = await makeLoaded()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.localizedDescription)
        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.options)
    }
}
