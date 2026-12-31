import BankCore
import XCTest

/// As somas de um mês, os dias e os nomes dos meses.
final class StatementSummaryTests: XCTestCase {
    func testGroupsByLocalDayNewestFirst() {
        // 23h50 e 0h10 são dias diferentes em São Paulo, mas o mesmo dia em UTC.
        let late = transaction(at: date("2026-03-10T23:50:00"))
        let early = transaction(at: date("2026-03-11T00:10:00"))
        let noon = transaction(at: date("2026-03-11T12:00:00"))

        let sections = StatementSection.group([late, noon, early], calendar: calendar)

        XCTAssertEqual(sections.map(\.transactions), [[noon, early], [late]])
    }

    func testDayTitles() {
        let now = date("2026-01-02T09:00:00")
        func title(_ day: String) -> String {
            StatementSection.group([transaction(at: date(day))], calendar: calendar)[0].title(now: now, calendar: calendar)
        }
        XCTAssertEqual(title("2026-01-02T01:00:00"), "Hoje")
        XCTAssertEqual(title("2026-01-01T23:00:00"), "Ontem")
        XCTAssertEqual(title("2025-12-20T10:00:00"), "20 de dezembro de 2025")
    }

    /// A escolha da pessoa vale mais que a regra, nos dois sentidos.
    func testThePersonDecidesWhatCounts() {
        let day = date("2026-03-10T10:00:00")
        var refund = transaction("Reembolso", .groceries, 100, at: day)
        refund.countsInTotalsChoice = false
        var bill = transaction("Fatura", .other, 40, purpose: .cardBill, at: day)
        XCTAssertEqual(bill.label, "Fatura do cartão")
        bill.countsInTotalsChoice = true
        XCTAssertEqual(bill.label, TransactionCategory.other.name)

        let summary = StatementSummary(transactions: [refund, bill], month: CalendarMonth(containing: day, calendar: calendar))
        XCTAssertEqual(summary.expense, 40)
        XCTAssertEqual(summary.spending.map(\.category), [.other])
    }

    func testSummaryAddsOnlyItsMonth() {
        let summary = StatementSummary(transactions: [
            transaction("Mercado", .groceries, 100, at: date("2026-03-30T10:00:00")),
            transaction("Feira", .groceries, 50, at: date("2026-03-05T10:00:00")),
            transaction("Ônibus", .transport, 20, at: date("2026-03-20T10:00:00")),
            transaction("Salário", .other, 900, .income, at: date("2026-03-05T08:00:00")),
            // Primeiro e último instantes do mês entram; os vizinhos, não. Em UTC, 31/3 às 23h59 já é abril.
            transaction("Dia 1", .health, 7, at: date("2026-03-01T00:00:00")),
            transaction("Dia 31", .health, 3, at: date("2026-03-31T23:59:59")),
            transaction("Fevereiro", .rent, 999, at: date("2026-02-28T23:59:59")),
            transaction("Abril", .rent, 999, at: date("2026-04-01T00:00:00")),
        ], month: CalendarMonth(containing: date("2026-03-15T12:00:00"), calendar: calendar))


        XCTAssertEqual(summary.income, 900)
        XCTAssertEqual(summary.expense, 180)
        XCTAssertEqual(summary.spending, [
            CategorySpending(category: .groceries, amount: 150),
            CategorySpending(category: .transport, amount: 20),
            CategorySpending(category: .health, amount: 10),
        ])
    }

    func testPendingPurchaseAlreadyCounts() {
        var purchase = transaction("Padaria", .restaurants, 38, at: Date())
        purchase.isPending = true
        let summary = StatementSummary(transactions: [purchase], month: CalendarMonth(containing: Date()))
        XCTAssertEqual(summary.expense, 38)
        XCTAssertEqual(summary.spending, [CategorySpending(category: .restaurants, amount: 38)])
    }

    func testIncomeHasNoCategory() {
        XCTAssertEqual(transaction("Salário", .other, 900, .income, at: Date()).label, "Entrada")
        XCTAssertEqual(transaction("Livraria", .gifts, at: Date()).label, "Presentes")
        XCTAssertEqual(transaction("Fatura", .other, purpose: .cardBill, at: Date()).label, "Fatura do cartão")
    }

    func testMonthNameShowsTheYearOnlyWhenItIsAnother() {
        let now = date("2026-01-02T09:00:00")
        let december = CalendarMonth(containing: date("2025-12-31T23:59:59"), calendar: calendar)
        XCTAssertEqual(december.name(now: now), "dezembro de 2025")
        XCTAssertEqual(december.title(now: now), "Dezembro de 2025")
        XCTAssertEqual(CalendarMonth(containing: now, calendar: calendar).title(now: now), "Janeiro")
    }

    /// Dólar somado a real daria um número que não existe.
    func testAnotherCurrencyStaysOutOfTheTotals() {
        var hotel = transaction("Hotel", .entertainment, 200, at: Date())
        hotel.currency = "USD"
        let summary = StatementSummary(
            transactions: [hotel, transaction(at: Date())], month: CalendarMonth(containing: Date())
        )
        XCTAssertEqual(summary.expense, 10)
        XCTAssertEqual(summary.foreignCount, 1)
        XCTAssertEqual(hotel.formattedAmount.filter { !$0.isWhitespace }, "-US$200,00")
    }

    func testTheBalanceIsNegativeWhenMoreWentOut() {
        XCTAssertEqual(summary([.groceries: 30]).balance, -30)
    }

    func testTheChartKeepsTheLargestAndAddsUpTheRest() {
        let six = summary([.groceries: 60, .restaurants: 50, .transport: 40, .health: 30, .gifts: 20, .rent: 10])
        XCTAssertEqual(six.largestSpending(restName: "Outras").largest, six.spending, "Seis cabem: não há o que juntar")
        XCTAssertEqual(six.largestSpending(restName: "Outras").rest, 0)

        let seven = summary([.groceries: 60, .restaurants: 50, .transport: 40, .health: 30, .gifts: 20, .rent: 10, .beauty: 5])
        let division = seven.largestSpending(restName: "Outras")
        XCTAssertEqual(division.largest.map(\.category), [.groceries, .restaurants, .transport, .health, .gifts])
        XCTAssertEqual(division.rest, 15)
    }

    /// Duas fatias com o mesmo nome se confundiriam no gráfico.
    func testACategoryNamedLikeTheRestJoinsIt() {
        var other = TransactionCategory.other
        other.name = "Outras"
        let summary = summary([other: 90, .groceries: 60, .restaurants: 50, .transport: 40, .health: 30, .gifts: 20, .rent: 10])
        let division = summary.largestSpending(restName: "Outras")
        XCTAssertEqual(division.largest.map(\.category), [.groceries, .restaurants, .transport, .health])
        XCTAssertEqual(division.rest, 120)
    }

    // MARK: - Apoio

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }()

    private func date(_ text: String) -> Date {
        try! Date(text + "-03:00", strategy: .iso8601)
    }

    private func transaction(
        _ title: String = "Compra",
        _ category: TransactionCategory = .other,
        _ amount: Decimal = 10,
        _ kind: TransactionKind = .expense,
        from source: TransactionSource? = nil,
        purpose: TransactionPurpose = .regular,
        at date: Date
    ) -> Transaction {
        Transaction(id: UUID(), title: title, category: category, amount: amount, kind: kind, date: date, source: source, purpose: purpose)
    }

    private func summary(_ amounts: [TransactionCategory: Decimal]) -> StatementSummary {
        let transactions = amounts.map { category, amount in
            Transaction(id: UUID(), title: category.name, category: category, amount: amount, kind: .expense, date: Date())
        }
        return StatementSummary(transactions: transactions, month: CalendarMonth(containing: Date()))
    }
}
