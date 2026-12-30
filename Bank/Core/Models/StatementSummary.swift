import Foundation

struct CategorySpending: Identifiable, Equatable {
    let category: TransactionCategory
    let amount: Decimal

    var id: String { category.id }
}

/// Quanto saiu de uma conta, de um cartão ou do dinheiro vivo.
struct SourceSpending: Identifiable, Equatable {
    static let unknownName = "Conta removida"

    /// Junta o cartão físico e o virtual do mesmo banco, que têm o mesmo nome e a mesma fatura.
    let name: String
    /// `nil` quando a conta ou o cartão não está mais no app.
    let kind: TransactionSource.Kind?
    let amount: Decimal

    var id: String { name }
}

/// Entradas, saídas e gastos por categoria e por origem de um mês. Fatura paga e transferência entre contas da pessoa não contam,
/// a não ser que ela tenha escolhido o contrário no lançamento.
struct StatementSummary: Equatable {
    let month: CalendarMonth
    let income: Decimal
    let expense: Decimal
    /// Do maior para o menor gasto.
    let spending: [CategorySpending]
    /// Do maior para o menor gasto.
    let spendingBySource: [SourceSpending]
    /// Lançamentos em outra moeda, que ficaram fora das somas.
    var foreignCount = 0

    /// O que sobrou. Negativo quando saiu mais do que entrou.
    var balance: Decimal { income - expense }

}

extension StatementSummary {
    init(transactions: [Transaction], month: CalendarMonth) {
        let counted = transactions.filter { $0.countsInTotals && month.contains($0.date) }
        let current = counted.filter { !$0.isForeign }
        let expenses = current.filter { $0.kind == .expense }

        self.init(
            month: month,
            income: current.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount },
            expense: expenses.reduce(0) { $0 + $1.amount },
            spending: Dictionary(grouping: expenses, by: \.category)
            .map { CategorySpending(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { ($0.amount, $1.category.name) > ($1.amount, $0.category.name) },
            spendingBySource: Dictionary(grouping: expenses) { $0.source?.name ?? SourceSpending.unknownName }
            .map { name, expenses in
                SourceSpending(name: name, kind: expenses.first?.source?.kind, amount: expenses.reduce(0) { $0 + $1.amount })
            }
            .sorted { ($0.amount, $1.name) > ($1.amount, $0.name) },
            foreignCount: counted.count - current.count
        )
    }
}

extension StatementSummary {
    var isEmpty: Bool { income == 0 && expense == 0 }

    /// - Parameter categoryID: `nil` soma todas.
    func expense(in categoryID: String?) -> Decimal {
        guard let categoryID else { return expense }
        return spending.first { $0.id == categoryID }?.amount ?? 0
    }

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
