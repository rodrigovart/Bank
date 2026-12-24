import Foundation

struct Account: Identifiable, Equatable {
    let id: UUID
    let holderName: String
    let agency: String
    let number: String
    var balance: Decimal
    var creditLimit: Decimal

    var formattedBalance: String {
        CurrencyFormatter.brl.string(from: balance)
    }
}
