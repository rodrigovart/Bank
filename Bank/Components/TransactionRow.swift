import BankDesignSystem
import SwiftUI

/// Linha de transação usada na Home e no Extrato.
struct TransactionRow: View {
    let transaction: Transaction
    var isAmountHidden = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: transaction.category)
            // Com letras muito grandes, o valor desce para o título não ser cortado.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    description
                    amount
                }
                Spacer(minLength: 0)
            } else {
                description
                Spacer(minLength: Spacing.small)
                amount
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var description: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(transaction.title)
                .font(.subheadline.weight(.medium))
            Text(transaction.category.rawValue)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var amount: some View {
        Text(isAmountHidden ? HiddenAmount.text : transaction.formattedAmount)
            .font(.subheadline.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(transaction.kind == .income ? Color.income : .primary)
    }

    private var accessibilityText: String {
        let amount = isAmountHidden
            ? HiddenAmount.accessibilityLabel
            : "\(transaction.kind.rawValue) de \(CurrencyFormatter.string(from: transaction.amount))"
        return "\(transaction.title), \(transaction.category.rawValue), \(amount)"
    }
}
