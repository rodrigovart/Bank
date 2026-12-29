import BankDesignSystem
import SwiftUI

/// Gastos por categoria de um mês.
struct SpendingView: View {
    let summary: StatementSummary

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false

    var body: some View {
        ScrollView {
            if summary.spending.isEmpty {
                BankEmptyState(
                    "Nenhum gasto no mês",
                    icon: .chart,
                    message: "As saídas de \(summary.month.name()) vão aparecer aqui."
                )
                .containerRelativeFrame(.vertical)
            } else {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    BankHighlightedValue(
                        label: "Saídas em \(summary.month.name())",
                        value: HiddenAmount.text(for: summary.expense, isHidden: hidesAmounts)
                    )
                    BankBarChart(items)
                }
                .surfaceCard()
                .padding(Spacing.medium)
            }
        }
        .appBackground()
        .navigationTitle("Gastos por categoria")
        .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var items: [BankBarChartItem] {
        summary.spending.map { item in
            BankBarChartItem(
                item.category.name,
                icon: item.category.icon,
                amount: item.amount,
                value: HiddenAmount.text(for: item.amount, isHidden: hidesAmounts)
            )
        }
    }
}
