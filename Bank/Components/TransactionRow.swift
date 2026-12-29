import BankDesignSystem
import SwiftUI

/// Linha de transação usada na Home e no Extrato.
struct TransactionRow: View {
    let transaction: Transaction
    var isAmountHidden = false

    var body: some View {
        BankListRow(
            transaction.title,
            // Com o espaço fixo antes do ponto, a segunda linha nunca começa por ele.
            subtitle: details(installment: transaction.installment?.text).joined(separator: "\u{00a0}· "),
            icon: icon,
            value: isAmountHidden ? HiddenAmount.text : transaction.formattedAmount,
            valueColor: transaction.kind == .income ? Color.income : .primary
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var icon: BankIcon {
        switch transaction.purpose {
        case .regular: return transaction.kind == .income ? .incoming : transaction.category.icon
        case .cardBill: return .card
        case .ownTransfer: return .bank
        }
    }

    private func details(installment: String?) -> [String] {
        [transaction.label, transaction.source?.name, installment, transaction.isPending ? "Pendente" : nil].compactMap { $0 }
    }

    private var accessibilityText: String {
        let amount = isAmountHidden
            ? HiddenAmount.accessibilityLabel
            : "\(transaction.kind.rawValue) de \(CurrencyFormatter.string(from: transaction.amount))"
        return ([transaction.title] + details(installment: transaction.installment?.spokenText) + [amount]).joined(separator: ", ")
    }
}
