import XCTest
@testable import Bank

@MainActor
final class HomeViewModelTests: XCTestCase {
    func testObserveRefreshesBalanceAfterPix() async throws {
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true))
        let viewModel = HomeViewModel(repository: repository)
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }

        try await waitUntil { viewModel.account != nil && !viewModel.isLoading }
        let before = try XCTUnwrap(viewModel.account).balance

        let sent = try await repository.sendPix(to: .ana, amount: 80)

        try await waitUntil { viewModel.account?.balance == before - 80 }
        try await waitUntil { viewModel.recentTransactions.first == sent }
    }

    func testLoadExposesErrorAndRecovers() async {
        let repository = BankRepositoryStub()
        repository.error = BankError.unavailable
        let viewModel = HomeViewModel(repository: repository)

        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
        XCTAssertFalse(viewModel.isLoading)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.account)
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = BankRepositoryStub()
        let viewModel = HomeViewModel(repository: repository)
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 2 }

        repository.holdsFetches = false
        repository.account.balance = 20
        await viewModel.load()
        repository.releaseFetch()
        repository.releaseFetch()
        await older.value

        XCTAssertEqual(viewModel.account?.balance, 20)
    }
}
