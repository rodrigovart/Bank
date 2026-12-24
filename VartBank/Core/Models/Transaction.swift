import Foundation

enum TransactionKind: String, CaseIterable, Identifiable {
    case income = "Entrada"
    case expense = "Saída"

    var id: String { rawValue }
}

struct Transaction: Identifiable, Equatable {
    let id: UUID
    let title: String
    let category: String
    let amount: Decimal
    let kind: TransactionKind
    let date: Date

    /// Valor com sinal: positivo para entrada, negativo para saída.
    var signedAmount: Decimal {
        kind == .income ? amount : -amount
    }

    var formattedAmount: String {
        let sign = kind == .income ? "+" : "-"
        return sign + " " + CurrencyFormatter.brl.string(from: amount)
    }
}
