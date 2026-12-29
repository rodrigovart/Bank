import Foundation

/// De onde a transação saiu ou onde entrou: uma conta ou um cartão.
struct TransactionSource: Hashable {
    enum Kind {
        case account
        case card
    }

    let id: UUID
    let kind: Kind
    let institution: String

    var name: String {
        switch kind {
        case .account: return institution
        case .card: return "Cartão \(institution)"
        }
    }
}
