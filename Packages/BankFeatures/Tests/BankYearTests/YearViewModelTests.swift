import BankCore
import BankSample
import BankTestSupport
import XCTest
@testable import BankYear

@MainActor
final class YearViewModelTests: XCTestCase {
    private let now = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 12)) ?? Date()

    func testChoosesAMonthAndACategory() async throws {
        let repository = ScreenRepositoryStub()
        repository.transactions = [
            make(30, .groceries, year: 2027, month: 1), make(900, .rent, year: 2026, month: 12),
        ]
        let now = now
        repository.now = { now }
        let viewModel = YearViewModel(repository: repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.selected?.expense, 30)
        XCTAssertTrue(viewModel.isCurrentMonthSelected)

        viewModel.selectMonth(CalendarMonth(containing: now).previous)
        viewModel.categoryID = "rent"
        XCTAssertEqual(viewModel.selected?.expense, 900)
        XCTAssertFalse(viewModel.isCurrentMonthSelected)
        XCTAssertEqual(viewModel.category, .rent)

        // O último gasto da categoria mudou para outra: sem o botão dela, o filtro ficaria preso.
        repository.transactions.removeLast()
        await viewModel.load()
        XCTAssertNil(viewModel.categoryID)
        XCTAssertEqual(viewModel.selected?.month, CalendarMonth(containing: now).previous)
    }

    func testTheCurrentMonthFollowsTheCalendar() async throws {
        let repository = ScreenRepositoryStub()
        repository.transactions = [make(30, year: 2027, month: 1)]
        let clock = Clock(now: now)
        repository.now = { clock.now }
        let viewModel = YearViewModel(repository: repository)
        await viewModel.load()
        viewModel.selectMonth(CalendarMonth(containing: now))

        clock.now = now.addingTimeInterval(86_400 * 30)
        await viewModel.load()
        XCTAssertEqual(viewModel.selected?.month, CalendarMonth(containing: clock.now))
        XCTAssertEqual(viewModel.selected?.expense, 0)
    }

    func testAnErrorIsShownAndRecovers() async {
        let repository = ScreenRepositoryStub()
        repository.error = BankError.unavailable
        let viewModel = YearViewModel(repository: repository)
        await viewModel.load()
        XCTAssertEqual(viewModel.errorMessage, BankError.unavailable.errorDescription)

        repository.error = nil
        await viewModel.load()
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNotNil(viewModel.overview)
    }

    func testLateResponseDoesNotReplaceANewerOne() async throws {
        let repository = ScreenRepositoryStub()
        let now = now
        repository.now = { now }
        let viewModel = YearViewModel(repository: repository)
        repository.holdsFetches = true

        let old = Task { await viewModel.load() }
        try await waitUntil { repository.heldFetchCount == 1 }
        repository.transactions = [make(30, year: 2027, month: 1)]
        repository.holdsFetches = false
        await viewModel.load()
        repository.releaseFetch()
        await old.value

        XCTAssertEqual(viewModel.selected?.expense, 30)
    }

    // MARK: - Apoio

    private func make(
        _ amount: Decimal, _ category: TransactionCategory = .other, _ kind: TransactionKind = .expense, year: Int, month: Int
    ) -> Transaction {
        let date = Calendar.current.date(from: DateComponents(year: year, month: month, day: 5, hour: 12)) ?? now
        return Transaction(id: UUID(), title: "Teste", category: category, amount: amount, kind: kind, date: date)
    }

    private func make(_ amount: Decimal, _ kind: TransactionKind, year: Int, month: Int) -> Transaction {
        make(amount, .other, kind, year: year, month: month)
    }

    private func make(_ amount: Decimal, _ kind: TransactionKind = .expense, source: TransactionSource?) -> Transaction {
        Transaction(id: UUID(), title: "Teste", category: .other, amount: amount, kind: kind, date: now, source: source)
    }
}
