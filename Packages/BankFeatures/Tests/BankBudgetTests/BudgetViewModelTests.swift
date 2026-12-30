import BankCore
import BankSample
import BankTestSupport
import XCTest
@testable import BankBudget

@MainActor
final class BudgetViewModelTests: XCTestCase {
    private let screens = ScreenRepositoryStub()

    func testTheBudgetFollowsALimitChange() async throws {
        let repository = SampleRepository()
        let viewModel = BudgetViewModel(repository: repository)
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
        let viewModel = BudgetViewModel(repository: screens)
        screens.error = BankError.unavailable
        await viewModel.load()
        XCTAssertNotNil(viewModel.errorMessage)
        screens.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.budget)
    }

    /// A lista e a tela da categoria leem em separado: os dois precisam dar o mesmo número.
    func testTheCategoryShowsWhereItsSpendingComesFrom() async throws {
        let repository = SampleRepository()
        let budget = try await repository.fetchBudget()
        let lines = budget.nearLimit + budget.onTrack + budget.withoutLimit + budget.unused
        let line = try XCTUnwrap(lines.first { $0.spent > 0 })

        let viewModel = CategoryBudgetViewModel(id: line.id, repository: repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.detail?.line, line)
        XCTAssertEqual(viewModel.detail?.transactions.reduce(0) { $0 + $1.amount }, line.spent)

        let removed = CategoryBudgetViewModel(id: "nao-existe", repository: repository)
        await removed.load()
        XCTAssertNil(removed.detail)
        XCTAssertEqual(removed.errorMessage, BankError.categoryNotFound.errorDescription)
    }

    /// Sem rede, o que já foi lido continua na tela, e ela tem o que avisar.
    func testAFailedRefreshKeepsTheCategoryOnScreen() async {
        let viewModel = CategoryBudgetViewModel(id: TransactionCategory.groceries.id, repository: screens)
        await viewModel.load()
        XCTAssertNotNil(viewModel.detail)

        screens.error = BankError.unavailable
        await viewModel.load()
        XCTAssertNotNil(viewModel.detail)
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
    }
}
