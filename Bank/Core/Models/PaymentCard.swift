import Foundation

enum CardType: String {
    case physical = "Físico"
    case virtual = "Virtual"
}

struct PaymentCard: Identifiable, Equatable {
    let id: UUID
    let institution: String
    let type: CardType
    let lastDigits: String
    let holderName: String
    var invoiceAmount: Decimal
    var availableLimit: Decimal
    var isBlocked: Bool

    var source: TransactionSource {
        TransactionSource(id: id, kind: .card, institution: institution)
    }

    var totalLimit: Decimal {
        invoiceAmount + availableLimit
    }

    /// Parte do limite já usada, de 0 a 1.
    var usedLimitFraction: Double {
        guard totalLimit > 0 else { return 0 }
        return NSDecimalNumber(decimal: invoiceAmount / totalLimit).doubleValue
    }
}
