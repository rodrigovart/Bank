import Foundation

/// O que a transação representa. Nem toda saída é um gasto, e nem toda entrada é dinheiro novo.
enum TransactionPurpose: String {
    case regular = "Comum"
    /// As compras do cartão já contaram no mês em que foram feitas: pagar a fatura não conta de novo.
    case cardBill = "Fatura do cartão"
    /// O dinheiro só mudou de conta.
    case ownTransfer = "Entre suas contas"

    var countsInTotals: Bool {
        switch self {
        case .regular: return true
        case .cardBill, .ownTransfer: return false
        }
    }
}
