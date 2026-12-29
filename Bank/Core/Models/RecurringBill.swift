import Foundation

/// Uma conta que se repete todo mês, como o aluguel.
struct RecurringBill: Identifiable, Equatable {
    let id: UUID
    var name: String
    /// O valor esperado. Quando ele muda todo mês, é o do último pagamento.
    var amount: Decimal
    var amountVaries: Bool
    /// De 1 a 31. Em um mês mais curto, vale o último dia.
    var dueDay: Int
    var category: TransactionCategory
    /// `nil` quando a conta ou o cartão não está mais no app.
    var source: TransactionSource?

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    static func validName(_ name: String) throws -> String {
        let name = name.withoutExtraSpaces
        if name.isEmpty { throw BankError.emptyBillName }
        if name.count > NewTransaction.maximumTitleLength { throw BankError.longTransactionTitle }
        return name
    }
}

/// Uma conta fixa em um mês, com o lançamento que a pagou.
struct MonthBill: Identifiable, Equatable {
    let bill: RecurringBill
    let dueDate: Date
    let payment: Transaction?

    var id: UUID { bill.id }
    var isPaid: Bool { payment != nil }
    /// O que foi pago ou, antes disso, o que se espera pagar.
    var amount: Decimal { payment?.amount ?? bill.amount }
}

/// As contas fixas de um mês, na ordem do vencimento.
struct MonthBills: Equatable {
    let month: CalendarMonth
    let pending: [MonthBill]
    let paid: [MonthBill]

    init(bills: [RecurringBill], transactions: [Transaction], month: CalendarMonth) {
        let payments = Dictionary(
            transactions.filter { month.contains($0.date) }.compactMap { transaction in
                transaction.billID.map { ($0, transaction) }
            },
            uniquingKeysWith: { first, _ in first }
        )
        let items = bills
            .map { MonthBill(bill: $0, dueDate: month.date(ofDay: $0.dueDay), payment: payments[$0.id]) }
            .sorted { ($0.dueDate, $0.bill.name) < ($1.dueDate, $1.bill.name) }
        self.month = month
        pending = items.filter { !$0.isPaid }
        paid = items.filter(\.isPaid)
    }

    var count: Int { pending.count + paid.count }
    var pendingTotal: Decimal { pending.reduce(0) { $0 + $1.amount } }
    var total: Decimal { paid.reduce(pendingTotal) { $0 + $1.amount } }

    /// Parte das contas já paga, de 0 a 1.
    var paidFraction: Double { count == 0 ? 0 : Double(paid.count) / Double(count) }
}
