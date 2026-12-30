import BankCore
import XCTest
@testable import BankCategories

@MainActor
final class CategoryEditorViewModelTests: XCTestCase {
    private let repository = CategoryRepositoryStub()

    private func makeViewModel(_ category: TransactionCategory? = nil) -> CategoryEditorViewModel {
        CategoryEditorViewModel(category: category, repository: repository)
    }

    func testANewCategoryIsAdded() async {
        let viewModel = makeViewModel()
        viewModel.name = "Pets"
        viewModel.monthlyLimit = 150

        let result = await viewModel.save()

        XCTAssertEqual(result, .saved)
        XCTAssertEqual(repository.added.map(\.name), ["Pets"])
        XCTAssertEqual(repository.added.first?.symbol, .pets)
        XCTAssertEqual(repository.added.first?.monthlyLimit, 150)
        XCTAssertTrue(repository.updated.isEmpty)
    }

    func testEditingKeepsTheIDAndZeroRemovesTheLimit() async {
        var category = TransactionCategory.entertainment
        category.monthlyLimit = 200
        let viewModel = makeViewModel(category)
        XCTAssertEqual(viewModel.monthlyLimit, 200)
        viewModel.name = "Diversão"
        viewModel.monthlyLimit = 0

        let result = await viewModel.save()

        XCTAssertEqual(result, .saved)
        XCTAssertEqual(repository.updated, [TransactionCategory(id: category.id, name: "Diversão", symbol: .entertainment)])
        XCTAssertTrue(repository.added.isEmpty)
    }

    func testDoubleTapSavesOnce() async {
        repository.delay = .milliseconds(20)
        let viewModel = makeViewModel()
        viewModel.name = "Pets"

        async let first = viewModel.save()
        async let second = viewModel.save()
        let results = await [first, second]

        XCTAssertEqual(results.compactMap { $0 }, [.saved])
        XCTAssertEqual(repository.added.count, 1)
    }

    func testNameErrorStaysInTheFieldUntilTheNameChanges() async {
        repository.error = BankError.duplicateCategoryName
        let viewModel = makeViewModel()
        viewModel.name = "Mercado"

        let result = await viewModel.save()

        XCTAssertNil(result)
        XCTAssertEqual(viewModel.nameError, BankError.duplicateCategoryName.localizedDescription)
        viewModel.name = "Mercado 2"
        XCTAssertNil(viewModel.nameError)
    }

    func testOtherFailuresAreReported() async {
        repository.error = BankError.unavailable
        let viewModel = makeViewModel(.gifts)
        let saving = await viewModel.save()
        let deleting = await viewModel.prepareDeletion()
        XCTAssertEqual(saving, .failed(BankError.unavailable.localizedDescription))
        XCTAssertEqual(deleting, .failed(BankError.unavailable.localizedDescription))
        XCTAssertNil(viewModel.deletion)
        XCTAssertFalse(viewModel.isWorking)
    }

    func testDeletingAsksWhereTheTransactionsGo() async {
        repository.transactionCount = 3
        let viewModel = makeViewModel(.gifts)

        let asking = await viewModel.prepareDeletion()

        XCTAssertNil(asking)
        XCTAssertEqual(viewModel.deletion?.transactionCount, 3)
        XCTAssertEqual(viewModel.deletion?.destinations, TransactionCategory.defaults.filter { $0 != .gifts })
        XCTAssertTrue(repository.deletions.isEmpty, "Nada sai antes da escolha")

        let result = await viewModel.delete(movingTransactionsTo: TransactionCategory.clothing.id)
        XCTAssertEqual(result, .deleted)
        XCTAssertNil(viewModel.deletion)
        XCTAssertEqual(repository.deletions, [["gifts", "clothing"]])
    }

    func testDeletingWithoutAChoiceUsesTheRequiredCategory() async {
        let viewModel = makeViewModel(.gifts)
        _ = await viewModel.delete()
        XCTAssertEqual(repository.deletions, [["gifts", "other"]])
        XCTAssertTrue(makeViewModel(.other).isRequired)
        XCTAssertFalse(viewModel.isRequired)
    }

    func testListRecoversFromAFailure() async {
        repository.error = BankError.unavailable
        let viewModel = CategoriesViewModel(repository: repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.localizedDescription)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.categories, TransactionCategory.defaults)
    }
}
