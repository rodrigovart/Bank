import Foundation

/// Os últimos 12 meses, contando o atual, e a média dos que já fecharam.
struct YearOverview: Equatable {
    static let monthCount = 12

    /// Do mais antigo para o atual.
    let months: [StatementSummary]
    /// O mês atual fica de fora, porque baixaria a média. Os de antes do primeiro lançamento também: a pessoa ainda não usava o app.
    let closedMonths: [StatementSummary]
    /// As que têm gasto em algum dos meses, da que mais pesou para a que menos pesou.
    let categories: [TransactionCategory]
    /// Alguma parte, como o nome dos bancos, não pôde ser lida agora.
    let isIncomplete: Bool

    /// - Parameter months: do mais antigo para o atual.
    init(months: [StatementSummary], isIncomplete: Bool = false) {
        self.months = months
        self.isIncomplete = isIncomplete
        closedMonths = Array(months.dropLast().drop { $0.isEmpty })
        categories = Dictionary(grouping: months.flatMap(\.spending), by: \.category)
            .mapValues { $0.reduce(0) { $0 + $1.amount } }
            .sorted { ($0.value, $1.key.name) > ($1.value, $0.key.name) }
            .map(\.key)
    }

    /// - Parameter transactions: em qualquer ordem, mas por data é mais rápido.
    init(transactions: [Transaction], now: Date = Date(), calendar: Calendar = .current) {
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

    var isEmpty: Bool { months.allSatisfy(\.isEmpty) }

    var closedIncome: Decimal { closedMonths.reduce(0) { $0 + $1.income } }
    var closedExpense: Decimal { closedMonths.reduce(0) { $0 + $1.expense } }
    var closedBalance: Decimal { closedIncome - closedExpense }
    /// `nil` enquanto nenhum mês fechou.
    var averageBalance: Decimal? { average(of: closedBalance) }

    /// - Parameter categoryID: `nil` soma todas.
    func averageExpense(in categoryID: String?) -> Decimal? {
        average(of: closedMonths.reduce(0) { $0 + $1.expense(in: categoryID) })
    }

    /// Quanto um mês fechado gastou a mais que a média, ou a menos quando negativo.
    /// `nil` no mês atual, que ainda não terminou, e quando não há outro mês para comparar.
    func differenceFromAverage(in month: StatementSummary, categoryID: String?) -> Decimal? {
        guard closedMonths.count > 1, closedMonths.contains(where: { $0.month == month.month }),
              let average = averageExpense(in: categoryID)
        else { return nil }
        return month.expense(in: categoryID) - average
    }

    /// Em centavos inteiros, para a diferença mostrada bater com os dois valores da tela.
    private func average(of total: Decimal) -> Decimal? {
        closedMonths.isEmpty ? nil : Decimal(cents: (total / Decimal(closedMonths.count)).cents)
    }
}
