import BankCore
import BankDesignSystem
import SwiftUI

/// Linha de transação usada na Home e no Extrato.
public struct TransactionRow: View {
    let transaction: BankCore.Transaction
    let isAmountHidden: Bool

    public init(transaction: BankCore.Transaction, isAmountHidden: Bool = false) {
        self.transaction = transaction
        self.isAmountHidden = isAmountHidden
    }

    public var body: some View {
        BankListRow(
            transaction.title,
            // Com o espaço fixo antes do ponto, a segunda linha nunca começa por ele.
            subtitle: details(installment: transaction.installment?.text).joined(separator: "\u{00a0}· "),
            badge: .icon(transaction.icon),
            value: isAmountHidden ? BankHiddenAmount.text : transaction.formattedAmount,
            valueColor: transaction.kind == .income ? Color.income : .primary,
            spokenSubtitle: details(installment: transaction.installment?.spokenText).joined(separator: ", "),
            spokenValue: isAmountHidden ? nil : transaction.spokenAmount
        )
    }

    private func details(installment: String?) -> [String] {
        [
            transaction.label,
            transaction.source?.name,
            installment,
            transaction.isPending ? "Pendente" : nil,
            transaction.billID != nil ? "Conta fixa" : nil,
            // Na fatura e na transferência, o próprio nome já diz. Aqui foi a pessoa que tirou, ou é outra moeda.
            transaction.purpose == .regular && (!transaction.countsInTotals || transaction.isForeign) ? "Fora das somas" : nil,
        ].compactMap { $0 }
    }
}

// O SwiftUI também tem um `Transaction`.
extension BankCore.Transaction {
    /// Para o VoiceOver: diz se entrou ou saiu, em vez de depender do sinal.
    public var spokenAmount: String { "\(kind.rawValue) de \(plainAmount)" }

    public var icon: BankIcon {
        switch visiblePurpose {
        case .regular: return kind == .income ? .incoming : category.icon
        case .cardBill: return .card
        case .ownTransfer: return .bank
        }
    }
}
