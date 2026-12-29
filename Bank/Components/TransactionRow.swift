import BankDesignSystem
import SwiftUI

/// Linha de transação usada na Home e no Extrato.
struct TransactionRow: View {
    let transaction: Transaction
    var isAmountHidden = false

    var body: some View {
        BankListRow(
            transaction.title,
            subtitle: details.joined(separator: " · "),
            icon: transaction.category.icon,
            value: isAmountHidden ? HiddenAmount.text : transaction.formattedAmount,
            valueColor: transaction.kind == .income ? Color.income : .primary
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var details: [String] {
        [transaction.category.rawValue, transaction.source?.name].compactMap { $0 }
    }

    private var accessibilityText: String {
        let amount = isAmountHidden
            ? HiddenAmount.accessibilityLabel
            : "\(transaction.kind.rawValue) de \(CurrencyFormatter.string(from: transaction.amount))"
        return ([transaction.title] + details + [amount]).joined(separator: ", ")
    }
}
