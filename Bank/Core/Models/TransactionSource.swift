import Foundation

/// De onde a transação saiu ou onde entrou: uma conta, um cartão ou o dinheiro vivo.
struct TransactionSource: Hashable {
    enum Kind {
        case account
        case card
        case cash
    }

    let id: UUID
    let kind: Kind
    let institution: String

    /// O dinheiro vivo não tem conta para guardar. O `id` fica gravado nos lançamentos e não pode mudar.
    static let cash = TransactionSource(
        id: UUID(uuid: (0xCA, 0x54, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, 1)), kind: .cash, institution: "Dinheiro"
    )

    var name: String {
        switch kind {
        case .account, .cash: return institution
        case .card: return "Cartão \(institution)"
        }
    }
}
