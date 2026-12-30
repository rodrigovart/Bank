import Foundation

struct Account: Identifiable, Equatable {
    let id: UUID
    let institution: String
    let holderName: String
    let agency: String
    let number: String
    var balance: Decimal
    var creditLimit: Decimal

    var source: TransactionSource {
        TransactionSource(id: id, kind: .account, institution: institution)
    }
}
