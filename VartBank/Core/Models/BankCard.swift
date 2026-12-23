import Foundation

enum CardType: String {
    case physical = "Físico"
    case virtual = "Virtual"
}

struct BankCard: Identifiable, Equatable {
    let id: UUID
    let type: CardType
    let lastDigits: String
    let holderName: String
    var invoiceAmount: Decimal
    var availableLimit: Decimal
    var isBlocked: Bool
}
