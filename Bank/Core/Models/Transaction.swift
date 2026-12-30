import Foundation

enum TransactionKind: String, CaseIterable, Identifiable {
    case income = "Entrada"
    case expense = "Saída"

    var id: String { rawValue }
}

struct Transaction: Identifiable, Equatable {
    let id: UUID
    let title: String
    /// Só vale para gasto. Uma entrada fica com a de reserva, que não aparece.
    var category: TransactionCategory
    let amount: Decimal
    var currency = CurrencyFormatter.realCode
    let kind: TransactionKind
    let date: Date
    /// `nil` quando a conta ou o cartão não está mais no app.
    var source: TransactionSource?
    var purpose = TransactionPurpose.regular
    /// `nil` em uma compra à vista.
    var installment: Installment?
    /// O banco ainda não confirmou. Já conta nas somas: o dinheiro está comprometido.
    var isPending = false
    /// O que a pessoa decidiu sobre entrar nas somas. `nil` segue a regra do `purpose`.
    var countsInTotalsChoice: Bool?
    /// A pessoa lançou à mão. Só este pode ser apagado: o resto é o que o banco informou.
    var isManual = false
    /// A conta fixa que este lançamento pagou.
    var billID: UUID?

    var countsInTotals: Bool { countsInTotalsChoice ?? purpose.countsInTotals }

    /// Em outra moeda, o valor não se soma aos outros.
    var isForeign: Bool { currency != CurrencyFormatter.realCode }

    /// Como a transação aparece. Uma fatura que a pessoa mandou contar passa a ser um gasto comum.
    var visiblePurpose: TransactionPurpose { countsInTotals ? .regular : purpose }

    /// O que a transação é, em uma palavra: a categoria só faz sentido em gasto de verdade.
    var label: String {
        if let title = visiblePurpose.title { return title }
        switch kind {
        case .income: return kind.rawValue
        case .expense: return category.name
        }
    }

    /// Valor com sinal: positivo para entrada, negativo para saída.
    var signedAmount: Decimal {
        kind == .income ? amount : -amount
    }

    /// Sem sinal.
    var plainAmount: String { CurrencyFormatter.string(from: amount, currency: currency) }

    var formattedAmount: String {
        let sign = kind == .income ? "+" : "-"
        return sign + " " + plainAmount
    }
}
