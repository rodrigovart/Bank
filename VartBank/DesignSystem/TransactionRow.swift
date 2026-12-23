import SwiftUI

/// Linha de transação usada na Home e no Extrato.
struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.title)
                    .font(.subheadline)
                Text(transaction.category)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(transaction.formattedAmount)
                .font(.subheadline.bold())
                .foregroundStyle(transaction.kind == .income ? .green : .primary)
        }
        .padding(.vertical, 4)
    }
}
