import BankCore
import XCTest
@testable import Bank

/// O mês das contas fixas e o vencimento.
final class BillModelTests: XCTestCase {
    // MARK: - Mês

    func testTheMonthSplitsPaidFromPendingInDueOrder() throws {
        let month = CalendarMonth(containing: try makeDate(2027, 2, 12))
        let rent = RecurringBill.sample("Aluguel", 1_800, day: 31)
        let internet = RecurringBill.sample("Internet", 100, day: 15)
        let power = RecurringBill.sample("Luz", 150, varies: true, day: 10)
        let bills = MonthBills(
            bills: [rent, power, internet],
            transactions: [
                try expense("Luz", 187, 2027, 2, 9, bill: power.id),
                try expense("Internet", 100, 2027, 1, 15, bill: internet.id),
            ],
            month: month
        )
        XCTAssertEqual(bills.pending.map(\.bill.name), ["Internet", "Aluguel"])
        XCTAssertEqual(bills.paid.map(\.bill.name), ["Luz"])
        XCTAssertEqual(bills.pendingTotal, 1_900)
        XCTAssertEqual(bills.total, 2_087, "A paga vale o que custou")
        XCTAssertEqual(bills.paidFraction, 1.0 / 3, accuracy: 0.001)
        XCTAssertEqual(bills.pending.last?.dueDate, Calendar.current.startOfDay(for: try makeDate(2027, 2, 28)))
        XCTAssertEqual(MonthBills(bills: [], transactions: [], month: month).paidFraction, 0)
    }

    func testTheDueStatus() throws {
        let now = try makeDate(2027, 1, 12)
        let expected: [(Int, BillDueStatus)] = [
            (11, .overdue), (12, .today), (13, .soon(days: 1)), (15, .soon(days: 3)), (16, .later),
        ]
        for (day, status) in expected {
            XCTAssertEqual(BillDueStatus(dueDate: CalendarMonth(containing: now).date(ofDay: day), now: now), status, "Dia \(day)")
        }
    }

    // MARK: - Apoio

    private func expense(
        _ title: String, _ amount: Decimal, _ year: Int, _ month: Int, _ day: Int, bill: UUID
    ) throws -> Transaction {
        Transaction(
            id: UUID(), title: title, category: .subscriptions, amount: amount, kind: .expense,
            date: try makeDate(year, month, day), billID: bill
        )
    }
}
