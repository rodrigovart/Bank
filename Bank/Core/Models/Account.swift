import Foundation

struct Account: Identifiable, Equatable {
    let id: UUID
    let institution: String
    let holderName: String
    let agency: String
    let number: String
    var balance: Decimal
    var creditLimit: Decimal

    var firstName: String {
        String(holderName.prefix { $0 != " " })
    }

    var source: TransactionSource {
        TransactionSource(id: id, kind: .account, institution: institution)
    }

    var formattedBalance: String {
        CurrencyFormatter.string(from: balance)
    }
}
