import BankCore
import XCTest
@testable import BankTransactions

@MainActor
final class TransactionDetailViewModelTests: XCTestCase {
    func testSavingWithoutTouchingAnythingKeepsEverything() async {
        let (viewModel, repository) = await makeLoaded(.groceries, placeCategoryID: "groceries")
        XCTAssertTrue(viewModel.appliesToPlace)
        let result = await viewModel.save()
        XCTAssertEqual(result, .saved)
        XCTAssertEqual(repository.edits, [TransactionEdit(categoryID: "groceries", countsInTotals: true, placeRule: .keep)])
    }

    /// Um presente comprado no mercado não muda o que o mercado é.
    func testAnotherCategoryJustOnceKeepsTheRuleOfThePlace() async {
        let (viewModel, repository) = await makeLoaded(.groceries, placeCategoryID: "groceries")
        viewModel.categoryID = "gifts"
        XCTAssertFalse(viewModel.appliesToPlace)
        _ = await viewModel.save()
        XCTAssertEqual(repository.edits, [TransactionEdit(categoryID: "gifts", countsInTotals: true, placeRule: .keep)])
    }

    func testTheSwitchCanBeTurnedOnBeforeChoosingTheCategory() async {
        let (viewModel, repository) = await makeLoaded(.other)
        XCTAssertFalse(viewModel.appliesToPlace)
        viewModel.appliesToPlace = true
        viewModel.categoryID = "gifts"
        XCTAssertTrue(viewModel.appliesToPlace)
        _ = await viewModel.save()
        XCTAssertEqual(repository.edits.map(\.placeRule), [.set])
    }

    func testTurningTheSwitchOffRemovesTheRule() async {
        let (viewModel, repository) = await makeLoaded(.groceries, placeCategoryID: "groceries")
        viewModel.appliesToPlace = false
        _ = await viewModel.save()
        XCTAssertEqual(repository.edits.map(\.placeRule), [.remove])
    }

    func testTurningTheSwitchOnAndOffChangesNothing() async {
        let (viewModel, repository) = await makeLoaded(.gifts, placeCategoryID: "groceries")
        viewModel.appliesToPlace = true
        viewModel.appliesToPlace = false
        _ = await viewModel.save()
        XCTAssertEqual(repository.edits.map(\.placeRule), [.keep])
    }

    func testDeletingOnceEvenWithADoubleTap() async {
        let (viewModel, repository) = await makeLoaded(.groceries)
        repository.delay = .milliseconds(20)
        async let first = viewModel.delete()
        async let second = viewModel.delete()
        let results = await [first, second]
        XCTAssertEqual(results.compactMap { $0 }, [.deleted])
        XCTAssertEqual(repository.deletions.count, 1)
    }

    func testCategoryOnlyShowsInWhatIsASpending() async {
        let (income, _) = await makeLoaded(.other, kind: .income)
        XCTAssertFalse(income.showsCategory)

        let (bill, repository) = await makeLoaded(.other, purpose: .cardBill)
        XCTAssertFalse(bill.countsInTotals)
        XCTAssertFalse(bill.showsCategory)
        bill.countsInTotals = true
        XCTAssertTrue(bill.showsCategory)
        bill.categoryID = "gifts"
        bill.appliesToPlace = true
        bill.countsInTotals = false
        _ = await bill.save()
        XCTAssertEqual(repository.edits, [TransactionEdit(categoryID: "other", countsInTotals: false, placeRule: .keep)])

        let (refund, _) = await makeLoaded(.groceries)
        refund.countsInTotals = false
        XCTAssertTrue(refund.showsCategory)
    }

    func testDoubleTapSavesOnce() async {
        let (viewModel, repository) = await makeLoaded(.groceries)
        repository.delay = .milliseconds(50)
        async let first = viewModel.save()
        async let second = viewModel.save()
        let results = await [first, second]
        XCTAssertEqual(results.compactMap { $0 }, [.saved])
        XCTAssertEqual(repository.edits.count, 1)
    }

    func testErrorsAreShownAndTheScreenCanTryAgain() async {
        let repository = TransactionRepositoryStub(detail: makeDetail(.groceries))
        repository.error = BankError.transactionNotFound
        let viewModel = TransactionDetailViewModel(id: UUID(), repository: repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.transactionNotFound.localizedDescription)
        let ignored = await viewModel.save()
        XCTAssertNil(ignored)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        repository.error = BankError.unavailable
        let failed = await viewModel.save()
        XCTAssertEqual(failed, .failed(BankError.unavailable.localizedDescription))
        XCTAssertFalse(viewModel.isWorking)
    }

    func testLoadingAgainKeepsWhatThePersonChanged() async {
        let (viewModel, _) = await makeLoaded(.groceries)
        viewModel.categoryID = "gifts"
        await viewModel.load()
        XCTAssertEqual(viewModel.categoryID, "gifts")
    }

    private func makeLoaded(
        _ category: TransactionCategory,
        kind: TransactionKind = .expense,
        purpose: TransactionPurpose = .regular,
        placeCategoryID: String? = nil
    ) async -> (TransactionDetailViewModel, TransactionRepositoryStub) {
        let detail = makeDetail(category, kind: kind, purpose: purpose, placeCategoryID: placeCategoryID)
        let repository = TransactionRepositoryStub(detail: detail)
        let viewModel = TransactionDetailViewModel(id: detail.transaction.id, repository: repository)
        await viewModel.load()
        return (viewModel, repository)
    }

    private func makeDetail(
        _ category: TransactionCategory,
        kind: TransactionKind = .expense,
        purpose: TransactionPurpose = .regular,
        placeCategoryID: String? = nil
    ) -> TransactionDetail {
        let transaction = Transaction(
            id: UUID(), title: "Mercado Aurora", category: category, amount: 10, kind: kind, date: Date(), purpose: purpose
        )
        return TransactionDetail(transaction: transaction, categories: TransactionCategory.defaults, placeCategoryID: placeCategoryID)
    }
}
