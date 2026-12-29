import XCTest
@testable import Bank

/// O mês das contas fixas, o vencimento e a sugestão, sem banco.
final class BillModelTests: XCTestCase {
    private let card = TransactionSource(id: UUID(), kind: .card, institution: "Banco Aurora")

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

    // MARK: - Sugestão

    func testARepeatedExpenseIsSuggested() throws {
        let suggestion = try suggest([
            expense("Nuvem", 9.90, 2026, 11, 23), expense("NUVEM", 9.90, 2026, 12, 25), expense("Nuvem", 9.90, 2027, 1, 23),
        ], on: makeDate(2027, 2, 10))
        XCTAssertEqual(suggestion?.monthCount, 3)
        XCTAssertEqual(suggestion?.bill.name, "Nuvem")
        XCTAssertEqual(suggestion?.bill.dueDay, 23)
        XCTAssertEqual(suggestion?.bill.amountVaries, false)
        XCTAssertEqual(suggestion?.bill.source, card)
    }

    func testADifferentAmountMeansItVaries() throws {
        let suggestion = try suggest([
            expense("Gás", 40, 2026, 11, 30), expense("Gás", 52, 2026, 12, 31), expense("Gás", 47, 2027, 2, 1),
            expense("Gás", 47, 2027, 1, 2),
        ], on: makeDate(2027, 2, 10))
        XCTAssertEqual(suggestion?.bill.amountVaries, true, "O dia 31 e o dia 1 são vizinhos")
        XCTAssertEqual(suggestion?.bill.amount, 47)
    }

    func testWhatIsNotABillIsNotSuggested() throws {
        let now = try makeDate(2027, 2, 10)
        let months = [(2026, 12), (2027, 1), (2027, 2)]
        func each(_ make: (Int, Int) throws -> Transaction) rethrows -> [Transaction] { try months.map(make) }

        let twoMonths = try each { try expense("Nuvem", 9, $0, $1, 5) }.dropLast()
        XCTAssertNil(try suggest(Array(twoMonths), on: now), "Dois meses ainda é pouco")
        let twice = try each { try expense("Mercado", 9, $0, $1, 5) } + [expense("Mercado", 9, 2027, 1, 7)]
        XCTAssertNil(try suggest(twice, on: now), "Mais de uma vez no mês")
        var day = 0
        let scattered = try each { day += 9; return try expense("Mercado", 9, $0, $1, day - 8) }
        XCTAssertNil(try suggest(scattered, on: now), "Sem dia certo")
        let installments = try each { try expense("Tênis", 9, $0, $1, 5, installment: Installment(number: 1, total: 6)) }
        XCTAssertNil(try suggest(installments, on: now), "A parcela acaba")
        let bills = try each { try expense("Luz", 9, $0, $1, 5, purpose: .cardBill) }
        XCTAssertNil(try suggest(bills, on: now), "A fatura não é um gasto")
        let known = try each { try expense("Nuvem", 9, $0, $1, 5) }
        XCTAssertNil(try suggest(known, on: now, ignoring: ["nuvem"]))
        XCTAssertNotNil(try suggest(known, on: now))
        XCTAssertNil(try suggest(known, on: makeDate(2027, 4, 10)), "Parou de ser cobrada")
    }

    // MARK: - Apoio

    private func suggest(_ transactions: [Transaction], on now: Date, ignoring places: Set<String> = []) -> BillSuggestion? {
        BillSuggester(now: now).suggestion(from: transactions, ignoredPlaces: places)
    }

    private func expense(
        _ title: String, _ amount: Decimal, _ year: Int, _ month: Int, _ day: Int, bill: UUID? = nil,
        installment: Installment? = nil, purpose: TransactionPurpose = .regular
    ) throws -> Transaction {
        Transaction(
            id: UUID(), title: title, category: .subscriptions, amount: amount, kind: .expense,
            date: try makeDate(year, month, day), source: card, purpose: purpose, installment: installment, billID: bill
        )
    }
}
