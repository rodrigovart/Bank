import Foundation

/// O gasto de uma categoria no mês, comparado com o limite dela.
struct CategoryBudget: Identifiable, Equatable {
    let category: TransactionCategory
    /// Do mais novo para o mais antigo.
    let transactions: [Transaction]
    /// Contas fixas da categoria ainda a pagar neste mês.
    let pendingBills: [MonthBill]

    var id: String { category.id }
    var spent: Decimal { transactions.reduce(0) { $0 + $1.amount } }
    var pending: Decimal { pendingBills.reduce(0) { $0 + $1.amount } }
    /// Negativo quando passou do limite. `nil` sem limite.
    var remaining: Decimal? { category.monthlyLimit.map { $0 - spent } }
    var isOver: Bool { remaining.map { $0 < 0 } ?? false }

    /// Parte do limite já usada: 1 é o limite inteiro. `nil` sem limite.
    var usedFraction: Double? {
        guard let limit = category.monthlyLimit, limit > 0 else { return nil }
        return NSDecimalNumber(decimal: spent / limit).doubleValue
    }

    /// O aluguel usa o limite inteiro todo mês, e isso não é um alerta.
    fileprivate var isOnlyBills: Bool { !transactions.isEmpty && transactions.allSatisfy { $0.billID != nil } }
}

/// Quanto ainda dá para gastar no mês, contando as contas fixas que faltam.
struct MonthBudget: Equatable {
    private static let nearFraction = 0.75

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
    /// Contando hoje.
    let daysLeft: Int

    init(categories: [TransactionCategory], transactions: [Transaction], bills: MonthBills, now: Date) {
        month = bills.month
        let expenses = Dictionary(
            grouping: transactions.filter { $0.kind == .expense && $0.countsInTotals && bills.month.contains($0.date) },
            by: \.category.id
        )
        let pendingBills = Dictionary(grouping: bills.pending, by: \.bill.category.id)
        let lines = categories.map {
            CategoryBudget(category: $0, transactions: expenses[$0.id] ?? [], pendingBills: pendingBills[$0.id] ?? [])
        }
        let limited = lines.filter { $0.usedFraction != nil }
        let used = limited.filter { $0.spent > 0 }.sorted { ($0.usedFraction ?? 0) > ($1.usedFraction ?? 0) }
        let isNear = { (line: CategoryBudget) in
            line.isOver || (!line.isOnlyBills && (line.usedFraction ?? 0) >= Self.nearFraction)
        }
        nearLimit = used.filter(isNear)
        onTrack = used.filter { !isNear($0) }
        unused = limited.filter { $0.spent == 0 }
        withoutLimit = lines.filter { $0.usedFraction == nil && ($0.spent > 0 || $0.pending > 0) }
        limit = limited.reduce(0) { $0 + ($1.category.monthlyLimit ?? 0) }
        spent = limited.reduce(0) { $0 + $1.spent }
        pending = limited.reduce(0) { $0 + $1.pending }
        daysLeft = bills.month.daysLeft(from: now)
    }

    var lines: [CategoryBudget] { nearLimit + onTrack + withoutLimit + unused }

    /// Negativo quando os gastos e as contas a pagar passam do orçamento.
    var free: Decimal { limit - spent - pending }

    /// Quanto gastar por dia até o fim do mês. `nil` quando não sobrou nada.
    var freePerDay: Decimal? {
        guard free > 0, daysLeft > 0 else { return nil }
        // Para baixo: seguir o número até o fim nunca passa do orçamento.
        var perDay = free / Decimal(daysLeft)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &perDay, 2, .down)
        return rounded
    }

    /// Parte do orçamento já gasta, de 0 a 1.
    var spentFraction: Double {
        limit > 0 ? min(1, NSDecimalNumber(decimal: spent / limit).doubleValue) : 0
    }
}
