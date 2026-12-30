import Foundation

/// O gasto de uma categoria no mês, comparado com o limite dela.
public struct CategoryBudget: Identifiable, Equatable, Sendable {
    public let category: TransactionCategory
    public let spent: Decimal
    /// Contas fixas da categoria ainda a pagar neste mês.
    public let pending: Decimal

    public init(category: TransactionCategory, spent: Decimal, pending: Decimal) {
        self.category = category
        self.spent = spent
        self.pending = pending
    }

    public var id: String { category.id }
    /// Negativo quando passou do limite. `nil` sem limite.
    public var remaining: Decimal? { category.monthlyLimit.map { $0 - spent } }
    public var isOver: Bool { remaining.map { $0 < 0 } ?? false }

    /// Parte do limite já usada: 1 é o limite inteiro. `nil` sem limite.
    public var usedFraction: Double? {
        guard let limit = category.monthlyLimit, limit > 0 else { return nil }
        return NSDecimalNumber(decimal: spent / limit).doubleValue
    }
}

/// De onde vem o gasto de uma categoria no mês.
public struct CategoryBudgetDetail: Equatable, Sendable {
    public let line: CategoryBudget
    /// Do mais novo para o mais antigo.
    public let transactions: [Transaction]
    public let pendingBills: [MonthBill]

    public init(line: CategoryBudget, transactions: [Transaction], pendingBills: [MonthBill]) {
        self.line = line
        self.transactions = transactions
        self.pendingBills = pendingBills
    }
}

/// Quanto ainda dá para gastar no mês, contando as contas fixas que faltam.
public struct MonthBudget: Equatable, Sendable {
    public let month: CalendarMonth
    /// Do mais usado para o menos usado.
    public let nearLimit: [CategoryBudget]
    public let onTrack: [CategoryBudget]
    public let withoutLimit: [CategoryBudget]
    public let unused: [CategoryBudget]
    /// A soma dos limites.
    public let limit: Decimal
    /// Só das categorias com limite: o resto não entra na conta.
    public let spent: Decimal
    public let pending: Decimal
    /// Quanto gastar por dia até o fim do mês. `nil` quando não sobrou nada.
    public let freePerDay: Decimal?
    /// As contas fixas não puderam ser lidas agora: o que está livre pode ser menos.
    public var isIncomplete = false

    public init(
        month: CalendarMonth, nearLimit: [CategoryBudget], onTrack: [CategoryBudget], withoutLimit: [CategoryBudget],
        unused: [CategoryBudget], limit: Decimal, spent: Decimal, pending: Decimal, freePerDay: Decimal?,
        isIncomplete: Bool = false
    ) {
        self.month = month
        self.nearLimit = nearLimit
        self.onTrack = onTrack
        self.withoutLimit = withoutLimit
        self.unused = unused
        self.limit = limit
        self.spent = spent
        self.pending = pending
        self.freePerDay = freePerDay
        self.isIncomplete = isIncomplete
    }

    /// Negativo quando os gastos e as contas a pagar passam do orçamento.
    public var free: Decimal { limit - spent - pending }

    /// Parte do orçamento já gasta, de 0 a 1.
    public var spentFraction: Double {
        limit > 0 ? min(1, NSDecimalNumber(decimal: spent / limit).doubleValue) : 0
    }
}
