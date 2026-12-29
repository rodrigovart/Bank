import Foundation

enum TransactionKind: String, CaseIterable, Identifiable {
    case income = "Entrada"
    case expense = "Saída"

    var id: String { rawValue }
}

struct Transaction: Identifiable, Equatable {
    let id: UUID
    let title: String
    let category: TransactionCategory
    let amount: Decimal
    let kind: TransactionKind
    let date: Date
    /// `nil` quando a conta ou o cartão não está mais no app.
    var source: TransactionSource?

    /// Valor com sinal: positivo para entrada, negativo para saída.
    var signedAmount: Decimal {
        kind == .income ? amount : -amount
    }

    var formattedAmount: String {
        let sign = kind == .income ? "+" : "-"
        return sign + " " + CurrencyFormatter.string(from: amount)
    }
}
