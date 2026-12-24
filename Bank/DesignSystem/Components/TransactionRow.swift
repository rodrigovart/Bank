import SwiftUI

/// Linha de transação usada na Home e no Extrato.
struct TransactionRow: View {
    let transaction: Transaction
    var isAmountHidden = false

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: transaction.category)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(2)
                Text(transaction.category.rawValue)
                    .font(.caption)
                    .foregroundStyle(Color(.textSecondary))
            }
            Spacer(minLength: Spacing.small)
            Text(isAmountHidden ? HiddenAmount.text : transaction.formattedAmount)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(transaction.kind == .income ? Color(.income) : .primary)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let amount = isAmountHidden
            ? HiddenAmount.accessibilityLabel
            : "\(transaction.kind.rawValue) de \(CurrencyFormatter.string(from: transaction.amount))"
        return "\(transaction.title), \(transaction.category.rawValue), \(amount)"
    }
}
