import BankCore
import Foundation
@testable import Bank

extension NewTransaction {
    /// Um gasto em dinheiro, agora.
    static func sample(_ title: String = "Feira do bairro", _ amount: Decimal = 45) -> NewTransaction {
        NewTransaction(
            title: title, amount: amount, kind: .expense, categoryID: "groceries", sourceID: TransactionSource.cash.id, date: Date()
        )
    }
}
