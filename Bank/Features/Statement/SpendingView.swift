import BankDesignSystem
import Charts
import SwiftUI

/// Gastos por categoria. Uma cor só: quem identifica a barra é o nome,
/// e o comprimento mostra o valor.
struct SpendingView: View {
    let summary: StatementSummary

    @ScaledMetric(relativeTo: .subheadline) private var rowHeight = 44

    var body: some View {
        ScrollView {
            if summary.spending.isEmpty {
                ContentUnavailableView(
                    "Nenhum gasto no período",
                    systemImage: "chart.bar",
                    description: Text("Suas saídas dos últimos 30 dias vão aparecer aqui.")
                )
                .containerRelativeFrame(.vertical)
            } else {
                VStack(alignment: .leading, spacing: Spacing.medium) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Saídas nos últimos 30 dias")
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                        Text(CurrencyFormatter.string(from: summary.expense))
                            .font(.title.bold())
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    chart
                }
                .surfaceCard()
                .padding(Spacing.medium)
            }
        }
        .appBackground()
        .navigationTitle("Gastos por categoria")
        .navigationBarTitleDisplayMode(.inline)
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
