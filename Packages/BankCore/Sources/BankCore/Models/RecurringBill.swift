import Foundation

/// Uma conta que se repete todo mês, como o aluguel.
public struct RecurringBill: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    /// O valor esperado. Quando ele muda todo mês, é o do último pagamento.
    public var amount: Decimal
    public var amountVaries: Bool
    /// De 1 a 31. Em um mês mais curto, vale o último dia.
    public var dueDay: Int
    public var category: TransactionCategory
    /// `nil` quando a conta ou o cartão não está mais no app.
    public var source: TransactionSource?
    /// A da conta de onde ela sai.
    public var currency = CurrencyFormatter.realCode

    public init(
        id: UUID, name: String, amount: Decimal, amountVaries: Bool, dueDay: Int, category: TransactionCategory,
        source: TransactionSource? = nil, currency: String = CurrencyFormatter.realCode
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.amountVaries = amountVaries
        self.dueDay = dueDay
        self.category = category
        self.source = source
        self.currency = currency
    }

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    public static func validName(_ name: String) throws -> String {
        let name = name.withoutExtraSpaces
        if name.isEmpty { throw BankError.emptyBillName }
        if name.count > NewTransaction.maximumTitleLength { throw BankError.longTransactionTitle }
        return name
    }
}

/// O lançamento que pagou uma conta fixa.
public struct BillPayment: Equatable, Sendable {
    public let date: Date
    public let amount: Decimal
    public var currency = CurrencyFormatter.realCode

    public init(date: Date, amount: Decimal, currency: String = CurrencyFormatter.realCode) {
        self.date = date
        self.amount = amount
        self.currency = currency
    }
}

/// Uma conta fixa em um mês, com o que a pagou.
public struct MonthBill: Identifiable, Equatable, Sendable {
    public let bill: RecurringBill
    public let dueDate: Date
    public let payment: BillPayment?

    public init(bill: RecurringBill, dueDate: Date, payment: BillPayment?) {
        self.bill = bill
        self.dueDate = dueDate
        self.payment = payment
    }

    public var id: UUID { bill.id }
    public var isPaid: Bool { payment != nil }
    /// O que foi pago ou, antes disso, o que se espera pagar.
    public var amount: Decimal { payment?.amount ?? bill.amount }
    public var currency: String { payment?.currency ?? bill.currency }
}

/// As contas fixas de um mês, na ordem do vencimento.
public struct MonthBills: Equatable, Sendable {
    public let month: CalendarMonth
    public let pending: [MonthBill]
    public let paid: [MonthBill]

    public init(month: CalendarMonth, pending: [MonthBill], paid: [MonthBill]) {
        self.month = month
        self.pending = pending
        self.paid = paid
    }

    public var count: Int { pending.count + paid.count }
    public var pendingTotal: Decimal { Self.total(of: pending) }
    public var total: Decimal { Self.total(of: pending + paid) }

    /// Parte das contas já paga, de 0 a 1.
    public var paidFraction: Double { count == 0 ? 0 : Double(paid.count) / Double(count) }

    /// Só em real, como todas as somas.
    private static func total(of items: [MonthBill]) -> Decimal {
        items.filter { $0.currency == CurrencyFormatter.realCode }.reduce(0) { $0 + $1.amount }
    }
}

/// Um gasto que parece uma conta fixa que a pessoa ainda não cadastrou.
public struct BillSuggestion: Equatable, Sendable {
    /// Em quantos meses seguidos apareceu.
    public let monthCount: Int
    public let bill: RecurringBill

    public init(monthCount: Int, bill: RecurringBill) {
        self.monthCount = monthCount
        self.bill = bill
    }
}

/// O que a tela das contas fixas mostra, lido de uma vez só.
public struct BillsOverview: Equatable, Sendable {
    public let bills: MonthBills
    /// Um gasto que se repete e ainda não é conta fixa.
    public let suggestion: BillSuggestion?
    /// Alguma parte, como o nome dos bancos, não pôde ser lida agora.
    public var isIncomplete = false

    public init(bills: MonthBills, suggestion: BillSuggestion?, isIncomplete: Bool = false) {
        self.bills = bills
        self.suggestion = suggestion
        self.isIncomplete = isIncomplete
    }
}
