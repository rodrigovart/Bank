import Foundation

/// O que a transação representa. Nem toda saída é um gasto, e nem toda entrada é dinheiro novo.
/// O valor do `case` fica gravado no banco local: mudar o texto da tela é em `title`.
enum TransactionPurpose: String {
    case regular
    /// As compras do cartão já contaram no mês em que foram feitas: pagar a fatura não conta de novo.
    case cardBill
    /// O dinheiro só mudou de conta.
    case ownTransfer

    /// `nil` na transação comum, que é apresentada pela categoria.
    var title: String? {
        switch self {
        case .regular: return nil
        case .cardBill: return "Fatura do cartão"
        case .ownTransfer: return "Entre suas contas"
        }
    }

    var countsInTotals: Bool {
        switch self {
        case .regular: return true
        case .cardBill, .ownTransfer: return false
        }
    }
}
