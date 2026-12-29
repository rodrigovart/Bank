import Foundation

/// Um gasto que parece uma conta fixa que a pessoa ainda não cadastrou.
struct BillSuggestion: Equatable {
    /// Em quantos meses seguidos apareceu.
    let monthCount: Int
    let bill: RecurringBill
}

/// Procura gastos que se repetem: o mesmo nome, uma vez por mês, mais ou menos no mesmo dia.
///
/// Na dúvida, não sugere. Uma pergunta errada cansa, e a pessoa sempre pode cadastrar a conta.
struct BillSuggester {
    static let minimumMonths = 3
    private static let longestDrift = 5

    let now: Date
    var calendar = Calendar.current

    /// - Parameter ignoredPlaces: nomes de contas já cadastradas ou que a pessoa recusou, vindos de `TransactionPlace`.
    func suggestion(from transactions: [Transaction], ignoredPlaces: Set<String>) -> BillSuggestion? {
        let expenses = transactions.filter {
            // Uma compra parcelada também se repete, mas acaba.
            $0.kind == .expense && $0.countsInTotals && $0.installment == nil && $0.billID == nil
        }
        return Dictionary(grouping: expenses) { TransactionPlace.key(for: $0.title) }
            .filter { !ignoredPlaces.contains($0.key) }
            .compactMap { suggestion(from: $0.value) }
            .max { ($0.monthCount, $1.bill.name) < ($1.monthCount, $0.bill.name) }
    }

    /// - Parameter expenses: todos do mesmo lugar.
    private func suggestion(from expenses: [Transaction]) -> BillSuggestion? {
        // Só o que dá para adicionar com um toque: com origem conhecida e um nome que cabe nas listas.
        guard let latest = expenses.max(by: { $0.date < $1.date }), latest.source != nil,
              let name = try? RecurringBill.validName(latest.title)
        else { return nil }
        let byMonth = Dictionary(grouping: expenses) { CalendarMonth(containing: $0.date, calendar: calendar) }
        let current = CalendarMonth(containing: now, calendar: calendar)
        // A deste mês pode ainda não ter sido cobrada.
        var month = byMonth[current] == nil ? current.previous : current
        var payments: [Transaction] = []
        while let found = byMonth[month] {
            // Mais de uma vez no mês é um lugar que a pessoa frequenta, e não uma conta.
            guard found.count == 1, isSameDay(found[0], latest) else { return nil }
            payments.append(found[0])
            month = month.previous
        }
        guard payments.count >= Self.minimumMonths else { return nil }
        return BillSuggestion(monthCount: payments.count, bill: RecurringBill(
            id: UUID(),
            name: name,
            amount: latest.amount,
            amountVaries: Set(payments.map(\.amount)).count > 1,
            dueDay: calendar.component(.day, from: latest.date),
            category: latest.category,
            source: latest.source
        ))
    }

    /// O dia 31 e o dia 2 são vizinhos: um fim de semana empurra a cobrança para o mês seguinte.
    private func isSameDay(_ first: Transaction, _ second: Transaction) -> Bool {
        let distance = abs(calendar.component(.day, from: first.date) - calendar.component(.day, from: second.date))
        return min(distance, 31 - distance) <= Self.longestDrift
    }
}
