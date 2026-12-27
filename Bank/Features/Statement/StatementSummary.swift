import Foundation

struct CategorySpending: Identifiable, Equatable {
    let category: TransactionCategory
    let amount: Decimal

    var id: TransactionCategory { category }
}

/// Entradas, saídas e gastos por categoria nos últimos 30 dias.
struct StatementSummary: Equatable {
    static let periodInDays = 30

    let income: Decimal
    let expense: Decimal
    /// Do maior para o menor gasto.
    let spending: [CategorySpending]

    init(transactions: [Transaction], now: Date = Date(), calendar: Calendar = .current) {
        let start = calendar.date(byAdding: .day, value: -Self.periodInDays, to: now) ?? now
        let recent = transactions.filter { $0.date > start && $0.date <= now }
        let expenses = recent.filter { $0.kind == .expense }

        income = recent.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
        expense = expenses.reduce(0) { $0 + $1.amount }
        spending = Dictionary(grouping: expenses, by: \.category)
            .map { CategorySpending(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { ($0.amount, $1.category.rawValue) > ($1.amount, $0.category.rawValue) }
    }
}

/// Transações de um mesmo dia.
struct StatementSection: Identifiable, Equatable {
    let day: Date
    let transactions: [Transaction]

    var id: Date { day }

    static func group(_ transactions: [Transaction], calendar: Calendar = .current) -> [StatementSection] {
        Dictionary(grouping: transactions) { calendar.startOfDay(for: $0.date) }
            .map { StatementSection(day: $0.key, transactions: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    func title(now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Hoje" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) { return "Ontem" }

        let isSameYear = calendar.isDate(day, equalTo: now, toGranularity: .year)
        let style = Date.FormatStyle(locale: Locale(identifier: "pt_BR"), calendar: calendar, timeZone: calendar.timeZone)
            .day().month(.wide)
        return day.formatted(isSameYear ? style : style.year())
    }
}
