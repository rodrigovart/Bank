import BankDesignSystem
import Charts
import SwiftUI

/// Gastos por categoria. Uma cor só: quem identifica a barra é o nome,
/// e o comprimento mostra o valor.
struct SpendingView: View {
    let summary: StatementSummary

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight = 44

    var body: some View {
        ScrollView {
            if summary.spending.isEmpty {
                EmptyStateView(
                    "Nenhum gasto no período",
                    icon: .chart,
                    message: "Suas saídas dos últimos 30 dias vão aparecer aqui."
                )
                .containerRelativeFrame(.vertical)
            } else {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    HighlightedValue(
                        label: "Saídas nos últimos 30 dias",
                        value: HiddenAmount.text(for: summary.expense, isHidden: hidesAmounts)
                    )
                    .accessibilityAmount("Saídas nos últimos 30 dias", summary.expense, isHidden: hidesAmounts)
                    // Com letras muito grandes, os valores sairiam do gráfico. Ocultos, as barras ainda mostrariam a proporção.
                    if typeSize.isAccessibilitySize || hidesAmounts { rows } else { chart }
                }
                .surfaceCard()
                .padding(Spacing.medium)
            }
        }
        .appBackground()
        .navigationTitle("Gastos por categoria")
        .toolbar { HideAmountsButton() }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var rows: some View {
        ForEach(summary.spending) { item in
            ListRow(
                item.category.rawValue,
                icon: item.category.icon,
                value: HiddenAmount.text(for: item.amount, isHidden: hidesAmounts)
            )
            .accessibilityAmount(item.category.rawValue, item.amount, isHidden: hidesAmounts)
        }
    }

    private var chart: some View {
        Chart(summary.spending) { item in
            BarMark(
                x: .value("Valor", item.amount),
                y: .value("Categoria", item.category.rawValue),
                height: .fixed(16)
            )
            .cornerRadius(4)
            .foregroundStyle(Color.brandPrimary)
            .annotation(position: .trailing, spacing: 6) {
                Text(CurrencyFormatter.string(from: item.amount))
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
            }
            .accessibilityLabel(item.category.rawValue)
            .accessibilityValue(CurrencyFormatter.string(from: item.amount))
        }
        .chartXAxis(.hidden)
        .chartXScale(domain: 0...upperBound)
        .chartYAxis {
            AxisMarks(preset: .aligned, position: .leading) { _ in
                AxisValueLabel()
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(height: rowHeight * CGFloat(summary.spending.count))
    }

    /// Folga à direita para o valor da maior barra caber no gráfico.
    private var upperBound: Decimal {
        (summary.spending.first?.amount ?? 1) * Decimal(1.5)
    }
}
