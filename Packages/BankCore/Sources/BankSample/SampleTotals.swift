import BankCore
import Foundation

// As contas que o servidor faz e manda prontas. Aqui elas servem só aos dados de exemplo.

extension MonthStatement {
    /// - Parameter transactions: de todos os meses.
    public init(month: CalendarMonth, transactions: [Transaction], now: Date) {
        var months: Set = [CalendarMonth(containing: now)]
        var last: CalendarMonth?
        // Perguntar o mês ao calendário a cada transação pesa em um histórico longo: só quando ele muda.
        for transaction in transactions where !(last?.contains(transaction.date) ?? false) {
            let month = CalendarMonth(containing: transaction.date)
            months.insert(month)
            last = month
        }
        self.init(month: month, months: months.sorted(by: >), transactions: transactions.filter { month.contains($0.date) })
    }
}

extension StatementSearch {
    public init(_ text: String, in transactions: [Transaction]) {
        self.init(transactions: transactions.filter {
            $0.title.localizedStandardContains(text) || $0.label.localizedStandardContains(text)
                || $0.source?.name.localizedStandardContains(text) == true
        })
    }
}

extension YearOverview {
    /// - Parameter transactions: em qualquer ordem, mas por data é mais rápido.
    public init(transactions: [Transaction], now: Date = Date(), calendar: Calendar = .current) {
        var month = CalendarMonth(containing: now, calendar: calendar)
        var range = [month]
        while range.count < Self.monthCount { range.append(range[range.count - 1].previous) }

        // Perguntar o mês ao calendário a cada transação pesa em um histórico longo: só quando ele muda.
        var byMonth: [CalendarMonth: [Transaction]] = [:]
        for transaction in transactions {
            if !month.contains(transaction.date) { month = CalendarMonth(containing: transaction.date, calendar: calendar) }
            byMonth[month, default: []].append(transaction)
        }

        self.init(months: range.reversed().map { StatementSummary(transactions: byMonth[$0] ?? [], month: $0) })
    }
}

extension MonthBills {
    public init(bills: [RecurringBill], transactions: [Transaction], month: CalendarMonth) {
        let payments = Dictionary(
            transactions.filter { month.contains($0.date) }.compactMap { transaction in
                transaction.billID.map { ($0, BillPayment(date: transaction.date, amount: transaction.amount)) }
            },
            uniquingKeysWith: { first, _ in first }
        )
        let items = bills
            .map { MonthBill(bill: $0, dueDate: month.date(ofDay: $0.dueDay), payment: payments[$0.id]) }
            .sorted { ($0.dueDate, $0.bill.name) < ($1.dueDate, $1.bill.name) }
        self.init(month: month, pending: items.filter { !$0.isPaid }, paid: items.filter(\.isPaid))
    }
}

extension CategoryBudgetDetail {
    public static func all(
        categories: [TransactionCategory], transactions: [Transaction], bills: MonthBills
    ) -> [CategoryBudgetDetail] {
        let expenses = Dictionary(
            grouping: transactions.filter {
                $0.kind == .expense && $0.countsInTotals && !$0.isForeign && bills.month.contains($0.date)
            },
            by: \.category.id
        )
        let pendingBills = Dictionary(grouping: bills.pending, by: \.bill.category.id)
        return categories.map { category in
            let transactions = expenses[category.id] ?? []
            let pending = pendingBills[category.id] ?? []
            return CategoryBudgetDetail(
                line: CategoryBudget(
                    category: category,
                    spent: transactions.reduce(0) { $0 + $1.amount },
                    pending: pending.reduce(0) { $0 + $1.amount }
                ),
                transactions: transactions,
                pendingBills: pending
            )
        }
    }

    /// O aluguel usa o limite inteiro todo mês, e isso não é um alerta.
    fileprivate var isOnlyBills: Bool { !transactions.isEmpty && transactions.allSatisfy { $0.billID != nil } }
}

extension MonthBudget {
    private static let nearFraction = 0.75

    public init(categories: [CategoryBudgetDetail], now: Date) {
        let limited = categories.filter { $0.line.usedFraction != nil }
        let used = limited.filter { $0.line.spent > 0 }.sorted { ($0.line.usedFraction ?? 0) > ($1.line.usedFraction ?? 0) }
        let isNear = { (item: CategoryBudgetDetail) in
            item.line.isOver || (!item.isOnlyBills && (item.line.usedFraction ?? 0) >= Self.nearFraction)
        }
        let month = CalendarMonth(containing: now)
        let limit = limited.reduce(0) { $0 + ($1.line.category.monthlyLimit ?? 0) }
        let spent = limited.reduce(0) { $0 + $1.line.spent }
        let pending = limited.reduce(0) { $0 + $1.line.pending }
        self.init(
            month: month,
            nearLimit: used.filter(isNear).map(\.line),
            onTrack: used.filter { !isNear($0) }.map(\.line),
            withoutLimit: categories.map(\.line).filter { $0.usedFraction == nil && ($0.spent > 0 || $0.pending > 0) },
            unused: limited.map(\.line).filter { $0.spent == 0 },
            limit: limit,
            spent: spent,
            pending: pending,
            freePerDay: Self.perDay(limit - spent - pending, days: month.daysLeft(from: now))
        )
    }

    private static func perDay(_ free: Decimal, days: Int) -> Decimal? {
        guard free > 0, days > 0 else { return nil }
        // Para baixo: seguir o número até o fim nunca passa do orçamento.
        var perDay = free / Decimal(days)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &perDay, 2, .down)
        return rounded
    }
}
