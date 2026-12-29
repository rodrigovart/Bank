import Foundation

struct CategorySpending: Identifiable, Equatable {
    let category: TransactionCategory
    let amount: Decimal

    var id: String { category.id }
}

/// Entradas, saídas e gastos por categoria de um mês. Fatura paga e transferência entre contas da pessoa não contam,
/// a não ser que ela tenha escolhido o contrário no lançamento.
struct StatementSummary: Equatable {
    let month: CalendarMonth
    let income: Decimal
    let expense: Decimal
    /// Do maior para o menor gasto.
    let spending: [CategorySpending]

    /// O que sobrou. Negativo quando saiu mais do que entrou.
    var balance: Decimal { income - expense }

    init(transactions: [Transaction], month: CalendarMonth) {
        let current = transactions.filter { $0.countsInTotals && month.contains($0.date) }
        let expenses = current.filter { $0.kind == .expense }

        self.month = month
        income = current.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
        expense = expenses.reduce(0) { $0 + $1.amount }
        spending = Dictionary(grouping: expenses, by: \.category)
            .map { CategorySpending(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { ($0.amount, $1.category.name) > ($1.amount, $0.category.name) }
    }
}

extension StatementSummary {
    /// As maiores categorias e a soma do resto, para um gráfico com lugar para `limit` partes, contando a do resto.
    /// - Parameter restName: uma categoria com este mesmo nome entra no resto: as duas se confundiriam.
    func largestSpending(limit: Int = 6, restName: String) -> (largest: [CategorySpending], rest: Decimal) {
        guard spending.count > limit else { return (spending, 0) }
        let largest = spending.prefix(limit - 1).filter { $0.category.name != restName }
        return (largest, expense - largest.reduce(0) { $0 + $1.amount })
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
        day.dayTitle(now: now, calendar: calendar)
    }
}
