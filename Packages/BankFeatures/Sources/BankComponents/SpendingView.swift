import BankCore
import BankDesignSystem
import SwiftUI

/// Gastos de um mês, por categoria ou por conta e cartão. Fica aqui porque três telas a abrem.
public struct SpendingView: View {
    private enum Grouping {
        case category, source
    }

    private let summary: StatementSummary

    @State private var grouping = Grouping.category
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false

    public init(summary: StatementSummary) {
        self.summary = summary
    }

    public var body: some View {
        ScrollView {
            if summary.spending.isEmpty {
                BankEmptyState(
                    "Nenhum gasto no mês",
                    icon: .chart,
                    message: "As saídas de \(summary.month.name()) vão aparecer aqui."
                )
                .containerRelativeFrame(.vertical)
            } else {
                VStack(spacing: Spacing.medium) {
                    BankSegmentedPicker("Separar por", selection: $grouping, options: [
                        BankPickerOption(.category, "Categoria"), BankPickerOption(.source, "Conta e cartão"),
                    ])
                    VStack(alignment: .leading, spacing: Spacing.medium) {
                        BankHighlightedValue(
                            label: "Saídas em \(summary.month.name())",
                            value: HiddenAmount.text(for: summary.expense, isHidden: hidesAmounts)
                        )
                        BankBarChart(items)
                    }
                    .surfaceCard()
                }
                .padding(Spacing.medium)
            }
        }
        .appBackground()
        .navigationTitle("Gastos do mês")
        .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var items: [BankBarChartItem] {
        switch grouping {
        case .category:
            summary.spending.map { item($0.category.name, icon: $0.category.icon, amount: $0.amount) }
        case .source:
            summary.spendingBySource.map { item($0.name, icon: $0.kind?.icon ?? .bank, amount: $0.amount) }
        }
    }

    private func item(_ name: String, icon: BankIcon, amount: Decimal) -> BankBarChartItem {
        BankBarChartItem(name, icon: icon, amount: amount, value: HiddenAmount.text(for: amount, isHidden: hidesAmounts))
    }
}
