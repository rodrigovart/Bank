import BankComponents
import BankCore
import BankDesignSystem
import BankTestSupport
import XCTest
@testable import Bank

@MainActor
final class HomeViewModelTests: XCTestCase {
    func testObserveRefreshesTheMonthAfterAChange() async throws {
        let repository = SampleRepository()
        let viewModel = HomeViewModel(repository: repository)
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }

        try await waitUntil { viewModel.overview != nil && !viewModel.isLoading }
        let before = try XCTUnwrap(viewModel.overview?.summary)

        try await repository.addTransaction(.sample("Feira do bairro", 80))

        try await waitUntil { viewModel.overview?.summary?.expense == before.expense + 80 }
        XCTAssertEqual(viewModel.overview?.summary?.balance, before.balance - 80)
    }

    func testTheMonthChangesWithTheDay() async throws {
        let repository = ScreenRepositoryStub()
        let january = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 31, hour: 12)))
        repository.transactions = [
            Transaction(id: UUID(), title: "Feira", category: .groceries, amount: 40, kind: .expense, date: january),
        ]
        let clock = Clock(now: january)
        repository.now = { clock.now }
        let viewModel = HomeViewModel(repository: repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.overview?.summary?.expense, 40)

        let observing = Task { await viewModel.observeDays() }
        defer { observing.cancel() }
        clock.now = january.addingTimeInterval(86_400)
        // Repete porque a tarefa pode ainda não estar ouvindo no primeiro aviso.
        try await waitUntil {
            NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
            return viewModel.overview?.summary?.expense == 0
        }
    }

    func testLoadExposesErrorAndRecovers() async {
        let repository = ScreenRepositoryStub()
        repository.error = BankError.unavailable
        let viewModel = HomeViewModel(repository: repository)

        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)
        XCTAssertFalse(viewModel.isLoading)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.overview)
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = ScreenRepositoryStub()
        let viewModel = HomeViewModel(repository: repository)
        repository.holdsFetches = true
        let older = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }

        repository.holdsFetches = false
        repository.balance = 20
        await viewModel.load()
        repository.releaseFetch()
        await older.value

        XCTAssertEqual(viewModel.overview?.banks?.total, 20)
    }
}

final class BankBadgeTests: XCTestCase {
    func testMonograms() {
        XCTAssertEqual(BankBadge.monogram(of: "Banco Horizonte"), "BH")
        XCTAssertEqual(BankBadge.monogram(of: "Itaú"), "It")
        XCTAssertEqual(BankBadge.monogram(of: ""), "")
    }
}
