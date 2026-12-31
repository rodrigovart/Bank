import Foundation

public enum TransactionKind: String, CaseIterable, Identifiable, Sendable {
    case income = "Entrada"
    case expense = "Saída"

    public var id: String { rawValue }
}

public struct Transaction: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    /// Só vale para gasto. Uma entrada fica com a de reserva, que não aparece.
    public var category: TransactionCategory
    public let amount: Decimal
    public var currency = CurrencyFormatter.realCode
    public let kind: TransactionKind
    public let date: Date
    /// `nil` quando a conta ou o cartão não está mais no app.
    public var source: TransactionSource?
    public var purpose = TransactionPurpose.regular
    /// `nil` em uma compra à vista.
    public var installment: Installment?
    /// O banco ainda não confirmou. Já conta nas somas: o dinheiro está comprometido.
    public var isPending = false
    /// O que a pessoa decidiu sobre entrar nas somas. `nil` segue a regra do `purpose`.
    public var countsInTotalsChoice: Bool?
    /// A pessoa lançou à mão. Só este pode ser apagado: o resto é o que o banco informou.
    public var isManual = false
    /// A conta fixa que este lançamento pagou.
    public var billID: UUID?

    public init(
        id: UUID, title: String, category: TransactionCategory, amount: Decimal,
        currency: String = CurrencyFormatter.realCode, kind: TransactionKind, date: Date, source: TransactionSource? = nil,
        purpose: TransactionPurpose = TransactionPurpose.regular, installment: Installment? = nil, isPending: Bool = false,
        countsInTotalsChoice: Bool? = nil, isManual: Bool = false, billID: UUID? = nil
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.amount = amount
        self.currency = currency
        self.kind = kind
        self.date = date
        self.source = source
        self.purpose = purpose
        self.installment = installment
        self.isPending = isPending
        self.countsInTotalsChoice = countsInTotalsChoice
        self.isManual = isManual
        self.billID = billID
    }

    public var countsInTotals: Bool { countsInTotalsChoice ?? purpose.countsInTotals }

    /// Em outra moeda, o valor não se soma aos outros.
    public var isForeign: Bool { currency != CurrencyFormatter.realCode }

    /// Como a transação aparece. Uma fatura que a pessoa mandou contar passa a ser um gasto comum.
    public var visiblePurpose: TransactionPurpose { countsInTotals ? .regular : purpose }

    /// O que a transação é, em uma palavra: a categoria só faz sentido em gasto de verdade.
    public var label: String {
        if let title = visiblePurpose.title { return title }
        switch kind {
        case .income: return kind.rawValue
        case .expense: return category.name
        }
    }

    /// Valor com sinal: positivo para entrada, negativo para saída.
    public var signedAmount: Decimal {
        kind == .income ? amount : -amount
    }

    /// Sem sinal.
    public var plainAmount: String { CurrencyFormatter.string(from: amount, currency: currency) }

    public var formattedAmount: String {
        let sign = kind == .income ? "+" : "-"
        return sign + " " + plainAmount
    }
}
