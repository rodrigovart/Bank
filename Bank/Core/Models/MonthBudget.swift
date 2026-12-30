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

// MARK: - Conta feita no app

// O servidor faz a mesma. Sai junto com o banco local.

extension CategoryBudgetDetail {
    static func all(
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

    init(categories: [CategoryBudgetDetail], now: Date) {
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
