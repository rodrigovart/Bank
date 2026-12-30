import Foundation

/// O gasto de uma categoria no mês, comparado com o limite dela.
struct CategoryBudget: Identifiable, Equatable {
    let category: TransactionCategory
    let spent: Decimal
    /// Contas fixas da categoria ainda a pagar neste mês.
    let pending: Decimal

    var id: String { category.id }
    /// Negativo quando passou do limite. `nil` sem limite.
    var remaining: Decimal? { category.monthlyLimit.map { $0 - spent } }
    var isOver: Bool { remaining.map { $0 < 0 } ?? false }

    /// Parte do limite já usada: 1 é o limite inteiro. `nil` sem limite.
    var usedFraction: Double? {
        guard let limit = category.monthlyLimit, limit > 0 else { return nil }
        return NSDecimalNumber(decimal: spent / limit).doubleValue
    }
}

/// De onde vem o gasto de uma categoria no mês.
struct CategoryBudgetDetail: Equatable {
    let line: CategoryBudget
    /// Do mais novo para o mais antigo.
    let transactions: [Transaction]
    let pendingBills: [MonthBill]
}

/// Quanto ainda dá para gastar no mês, contando as contas fixas que faltam.
struct MonthBudget: Equatable {
    let month: CalendarMonth
    /// Do mais usado para o menos usado.
    let nearLimit: [CategoryBudget]
    let onTrack: [CategoryBudget]
    let withoutLimit: [CategoryBudget]
    let unused: [CategoryBudget]
    /// A soma dos limites.
    let limit: Decimal
    /// Só das categorias com limite: o resto não entra na conta.
    let spent: Decimal
    let pending: Decimal
    /// Quanto gastar por dia até o fim do mês. `nil` quando não sobrou nada.
    let freePerDay: Decimal?
    /// As contas fixas não puderam ser lidas agora: o que está livre pode ser menos.
    var isIncomplete = false

    /// Negativo quando os gastos e as contas a pagar passam do orçamento.
    var free: Decimal { limit - spent - pending }

    /// Parte do orçamento já gasta, de 0 a 1.
    var spentFraction: Double {
        limit > 0 ? min(1, NSDecimalNumber(decimal: spent / limit).doubleValue) : 0
    }
}
