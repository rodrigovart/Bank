import Foundation

public struct CategorySpending: Identifiable, Equatable, Sendable {
    public let category: TransactionCategory
    public let amount: Decimal

    public init(category: TransactionCategory, amount: Decimal) {
        self.category = category
        self.amount = amount
    }

    public var id: String { category.id }
}

/// Quanto saiu de uma conta, de um cartão ou do dinheiro vivo.
public struct SourceSpending: Identifiable, Equatable, Sendable {
    public static let unknownName = "Conta removida"

    /// Junta o cartão físico e o virtual do mesmo banco, que têm o mesmo nome e a mesma fatura.
    public let name: String
    /// `nil` quando a conta ou o cartão não está mais no app.
    public let kind: TransactionSource.Kind?
    public let amount: Decimal

    public init(name: String, kind: TransactionSource.Kind?, amount: Decimal) {
        self.name = name
        self.kind = kind
        self.amount = amount
    }

    public var id: String { name }
}

/// Entradas, saídas e gastos por categoria e por origem de um mês. Fatura paga e transferência entre contas da pessoa não contam,
/// a não ser que ela tenha escolhido o contrário no lançamento.
public struct StatementSummary: Equatable, Sendable {
    public let month: CalendarMonth
    public let income: Decimal
    public let expense: Decimal
    /// Do maior para o menor gasto.
    public let spending: [CategorySpending]
    /// Do maior para o menor gasto.
    public let spendingBySource: [SourceSpending]
    /// Lançamentos em outra moeda, que ficaram fora das somas.
    public var foreignCount = 0

    public init(
        month: CalendarMonth, income: Decimal, expense: Decimal, spending: [CategorySpending],
        spendingBySource: [SourceSpending], foreignCount: Int = 0
    ) {
        self.month = month
        self.income = income
        self.expense = expense
        self.spending = spending
        self.spendingBySource = spendingBySource
        self.foreignCount = foreignCount
    }

    /// O que sobrou. Negativo quando saiu mais do que entrou.
    public var balance: Decimal { income - expense }

}

extension StatementSummary {
    public init(transactions: [Transaction], month: CalendarMonth) {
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
    public var isEmpty: Bool { income == 0 && expense == 0 }

    /// - Parameter categoryID: `nil` soma todas.
    public func expense(in categoryID: String?) -> Decimal {
        guard let categoryID else { return expense }
        return spending.first { $0.id == categoryID }?.amount ?? 0
    }

    /// As maiores categorias e a soma do resto, para um gráfico com lugar para `limit` partes, contando a do resto.
    /// - Parameter restName: uma categoria com este mesmo nome entra no resto: as duas se confundiriam.
    public func largestSpending(limit: Int = 6, restName: String) -> (largest: [CategorySpending], rest: Decimal) {
        guard spending.count > limit else { return (spending, 0) }
        let largest = spending.prefix(limit - 1).filter { $0.category.name != restName }
        return (largest, expense - largest.reduce(0) { $0 + $1.amount })
    }
}

/// Transações de um mesmo dia.
public struct StatementSection: Identifiable, Equatable, Sendable {
    public let day: Date
    public let transactions: [Transaction]

    public init(day: Date, transactions: [Transaction]) {
        self.day = day
        self.transactions = transactions
    }

    public var id: Date { day }

    public static func group(_ transactions: [Transaction], calendar: Calendar = .current) -> [StatementSection] {
        Dictionary(grouping: transactions) { calendar.startOfDay(for: $0.date) }
            .map { StatementSection(day: $0.key, transactions: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    public func title(now: Date = Date(), calendar: Calendar = .current) -> String {
        day.dayTitle(now: now, calendar: calendar)
    }
}
