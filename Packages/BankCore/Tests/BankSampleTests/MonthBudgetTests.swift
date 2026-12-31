import BankCore
import BankTestSupport
import XCTest
@testable import BankSample

final class MonthBudgetTests: XCTestCase {
    private var now: Date!

    override func setUpWithError() throws {
        now = try makeDate(2027, 1, 22)
    }

    func testTheFreeAmountCountsThePendingBills() throws {
        let budget = try makeBudget(
            [limited(.groceries, 900), limited(.utilities, 300)],
            [expense(.groceries, 300), expense(.utilities, 100)],
            [.sample("Internet", 95, day: 25, category: .utilities)]
        )
        XCTAssertEqual(budget.limit, 1_200)
        XCTAssertEqual(budget.spent, 400)
        XCTAssertEqual(budget.pending, 95)
        XCTAssertEqual(budget.free, 705)
        XCTAssertEqual(budget.freePerDay, 70.5, "De 22 a 31 são 10 dias, contando hoje")
        XCTAssertEqual(budget.spentFraction, 1.0 / 3, accuracy: 0.001)
    }

    /// Arredondar para cima passaria do orçamento no fim do mês.
    func testTheAmountPerDayIsRoundedDown() throws {
        now = try makeDate(2027, 1, 29)
        XCTAssertEqual(try makeBudget([limited(.groceries, 200)], []).freePerDay, Decimal(string: "66.66"))
    }

    func testAnOverspentMonthHasNothingPerDay() throws {
        let budget = try makeBudget([limited(.groceries, 100)], [expense(.groceries, 130)])
        XCTAssertEqual(budget.free, -30)
        XCTAssertNil(budget.freePerDay)
        XCTAssertEqual(budget.spentFraction, 1)
        XCTAssertEqual(budget.nearLimit.first?.isOver, true)
        XCTAssertEqual(budget.nearLimit.first?.remaining, -30)
    }

    func testTheGroupsFollowTheUse() throws {
        let rent = RecurringBill.sample("Aluguel", 1_800, category: .rent)
        let budget = try makeBudget(
            [
                limited(.groceries, 100), limited(.restaurants, 100), limited(.health, 100), limited(.gifts, 100),
                limited(.rent, 1_800), limited(.beauty, nil), limited(.clothing, nil),
            ],
            [
                expense(.groceries, 75), expense(.restaurants, 120), expense(.health, 74), expense(.beauty, 10),
                expense(.rent, 1_800, bill: rent.id),
            ],
            [rent]
        )
        XCTAssertEqual(budget.nearLimit.map(\.id), ["restaurants", "groceries"])
        XCTAssertEqual(budget.onTrack.map(\.id), ["rent", "health"], "O aluguel usa o limite inteiro todo mês")
        XCTAssertEqual(budget.unused.map(\.id), ["gifts"])
        XCTAssertEqual(budget.withoutLimit.map(\.id), ["beauty"])
        XCTAssertEqual(budget.spent, 2_069, "Sem limite, não entra na conta")
    }

    func testOnlyTheExpensesOfTheMonthCount() throws {
        let budget = try makeBudget([limited(.groceries, 100)], [
            expense(.groceries, 10),
            expense(.groceries, 20, date: makeDate(2026, 12, 31)),
            expense(.groceries, 30, kind: .income),
            expense(.groceries, 40, purpose: .cardBill),
        ])
        XCTAssertEqual(budget.spent, 10)
    }

    /// Somar dólar com real daria um número errado. O servidor faz igual.
    func testAnotherCurrencyStaysOut() throws {
        var foreign = expense(.groceries, 40)
        foreign.currency = "USD"
        let budget = try makeBudget([limited(.groceries, 100)], [expense(.groceries, 10), foreign])
        XCTAssertEqual(budget.spent, 10)
    }

    func testWithoutLimitsThereIsNoBudget() throws {
        let budget = try makeBudget([limited(.groceries, nil)], [expense(.groceries, 10)])
        XCTAssertEqual(budget.limit, 0)
        XCTAssertEqual(budget.spentFraction, 0)
        XCTAssertEqual(budget.withoutLimit.count, 1)
    }

    // MARK: - Apoio

    private func makeBudget(
        _ categories: [TransactionCategory], _ transactions: [Transaction], _ bills: [RecurringBill] = []
    ) throws -> MonthBudget {
        let month = CalendarMonth(containing: now)
        return MonthBudget(categories: CategoryBudgetDetail.all(
            categories: categories, transactions: transactions,
            bills: MonthBills(bills: bills, transactions: transactions, month: month)
        ), now: now)
    }

    private func limited(_ category: TransactionCategory, _ limit: Decimal?) -> TransactionCategory {
        var category = category
        category.monthlyLimit = limit
        return category
    }

    private func expense(
        _ category: TransactionCategory, _ amount: Decimal, kind: TransactionKind = .expense,
        purpose: TransactionPurpose = .regular, bill: UUID? = nil, date: Date? = nil
    ) -> Transaction {
        Transaction(
            id: UUID(), title: "Teste", category: category, amount: amount, kind: kind, date: date ?? now,
            purpose: purpose, billID: bill
        )
    }
}
