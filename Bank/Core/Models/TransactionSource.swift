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
    /// O nome que o servidor manda. Ele diferencia duas contas do mesmo banco, como a corrente e a poupança.
    var fullName: String?

    /// O dinheiro vivo não tem conta para guardar. O `id` fica gravado nos lançamentos e não pode mudar.
    static let cash = TransactionSource(
        id: UUID(uuid: (0xCA, 0x54, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, 1)), kind: .cash, institution: "Dinheiro"
    )

    /// Em um cartão não entra dinheiro à mão: pagar a fatura é uma saída da conta, e o estorno quem traz é o banco.
    func accepts(_ kind: TransactionKind) -> Bool {
        kind == .expense || self.kind != .card
    }

    var name: String {
        if let fullName { return fullName }
        return kind == .card ? "Cartão \(institution)" : institution
    }
}
