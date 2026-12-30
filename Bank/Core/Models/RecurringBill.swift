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
    /// A da conta de onde ela sai.
    var currency = CurrencyFormatter.realCode

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    static func validName(_ name: String) throws -> String {
        let name = name.withoutExtraSpaces
        if name.isEmpty { throw BankError.emptyBillName }
        if name.count > NewTransaction.maximumTitleLength { throw BankError.longTransactionTitle }
        return name
    }
}

/// O lançamento que pagou uma conta fixa.
struct BillPayment: Equatable {
    let date: Date
    let amount: Decimal
    var currency = CurrencyFormatter.realCode
}

/// Uma conta fixa em um mês, com o que a pagou.
struct MonthBill: Identifiable, Equatable {
    let bill: RecurringBill
    let dueDate: Date
    let payment: BillPayment?

    var id: UUID { bill.id }
    var isPaid: Bool { payment != nil }
    /// O que foi pago ou, antes disso, o que se espera pagar.
    var amount: Decimal { payment?.amount ?? bill.amount }
    var currency: String { payment?.currency ?? bill.currency }
}

/// As contas fixas de um mês, na ordem do vencimento.
struct MonthBills: Equatable {
    let month: CalendarMonth
    let pending: [MonthBill]
    let paid: [MonthBill]

    var count: Int { pending.count + paid.count }
    var pendingTotal: Decimal { Self.total(of: pending) }
    var total: Decimal { Self.total(of: pending + paid) }

    /// Parte das contas já paga, de 0 a 1.
    var paidFraction: Double { count == 0 ? 0 : Double(paid.count) / Double(count) }

    /// Só em real, como todas as somas.
    private static func total(of items: [MonthBill]) -> Decimal {
        items.filter { $0.currency == CurrencyFormatter.realCode }.reduce(0) { $0 + $1.amount }
    }
}

/// Um gasto que parece uma conta fixa que a pessoa ainda não cadastrou.
struct BillSuggestion: Equatable {
    /// Em quantos meses seguidos apareceu.
    let monthCount: Int
    let bill: RecurringBill
}

/// O que a tela das contas fixas mostra, lido de uma vez só.
struct BillsOverview: Equatable {
    let bills: MonthBills
    /// Um gasto que se repete e ainda não é conta fixa.
    let suggestion: BillSuggestion?
    /// Alguma parte, como o nome dos bancos, não pôde ser lida agora.
    var isIncomplete = false
}
