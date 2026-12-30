import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// Entradas e gastos dos últimos 12 meses, no total ou de uma categoria só.
public struct YearView: View {
    @StateObject private var viewModel: YearViewModel

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var isChoosingMonth = false
    @State private var isShowingSpending = false
    @State private var notice: BankNotice?

    public init(repository: any YearRepository) {
        _viewModel = StateObject(wrappedValue: YearViewModel(repository: repository))
    }

    public var body: some View {
        ScrollView {
            if let overview = viewModel.overview, let selected = viewModel.selected {
                if overview.isEmpty {
                    BankEmptyState(
                        "Nenhum lançamento",
                        icon: .chart,
                        message: "As entradas e os gastos dos últimos 12 meses vão aparecer aqui."
                    )
                    .containerRelativeFrame(.vertical)
                } else {
                    content(overview, selected: selected)
                }
            } else if let error = viewModel.errorMessage {
                BankErrorState(message: error) { await viewModel.load() }
                    .containerRelativeFrame(.vertical)
            } else {
                BankLoadingState()
                    .containerRelativeFrame(.vertical)
            }
        }
        .refreshable {
            await viewModel.load()
            // Com algo na tela, a falha vira um aviso. Sem nada, quem mostra o erro é ela.
            if viewModel.overview != nil, let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
        }
        .appBackground()
        .notice($notice)
        .navigationTitle("Últimos 12 meses")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
        .navigationDestination(isPresented: $isShowingSpending) {
            if let selected = viewModel.selected { SpendingView(summary: selected) }
        }
        .bottomSheet(isPresented: $isChoosingMonth) { monthChoice }
        .task { await viewModel.observe() }
        .task { await viewModel.observeDays() }
    }

    private func content(_ overview: YearOverview, selected: StatementSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            closedMonths(overview)
            if overview.isIncomplete {
                BankIconNote("Parte dos nomes não pôde ser lida agora. Puxe para atualizar.", icon: .offline)
            }
            if !overview.categories.isEmpty { categoryPicker(overview.categories) }
            chart(overview, selected: selected)
            // As colunas são estreitas: aqui a mesma escolha tem o tamanho de um toque confortável.
            BankPickerButton(
                "Mês", value: selected.month.title(), icon: .calendar, spokenValue: selected.month.name()
            ) { isChoosingMonth = true }
            if let category = viewModel.category {
                categoryMonth(category, in: selected, of: overview)
            } else {
                month(selected, of: overview)
                if !selected.spending.isEmpty { largestSpending(of: selected, in: overview) }
            }
        }
        .padding(Spacing.medium)
    }

    // MARK: - Meses fechados

    private func closedMonths(_ overview: YearOverview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            if let average = overview.averageBalance {
                BankHighlightedValue(label: closedTitle(count: overview.closedMonths.count), value: text(overview.closedBalance))
                VStack(spacing: Spacing.small) {
                    BankDetailRow(label: "Entradas", value: text(overview.closedIncome))
                    BankDetailRow(label: "Gastos", value: text(overview.closedExpense))
                    BankDetailRow(label: "Saldo por mês, em média", value: text(average))
                }
                if let current = overview.months.last {
                    BankText("\(current.month.title()) entra na conta quando fechar.", .detail)
                }
            } else {
                BankText("O balanço aparece quando o primeiro mês fechar.", .detail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }

    private func closedTitle(count: Int) -> String {
        count == 1 ? "Saldo de 1 mês fechado" : "Saldo de \(count) meses fechados"
    }

    // MARK: - Gráfico

    private func categoryPicker(_ categories: [TransactionCategory]) -> some View {
        BankChipPicker(
            "Categoria",
            selection: $viewModel.categoryID,
            options: [BankPickerOption(nil, "Tudo")] + categories.map { BankPickerOption($0.id, $0.name) }
        ) { id in
            categories.first { $0.id == id }.map { .icon($0.icon) }
        }
    }

    private func chart(_ overview: YearOverview, selected: StatementSummary) -> some View {
        let category = viewModel.category
        return BankColumnChart(
            category.map { "\($0.name) por mês" } ?? "Entradas e gastos por mês",
            items: overview.months.map { chartItem($0, category: category) },
            series: category.map { [$0.name] } ?? ["Entradas", "Gastos"],
            average: overview.averageExpense(in: category?.id).map {
                BankColumnChartAverage("\(category == nil ? "Média gasta" : "Média") \(text($0))", amount: $0)
            },
            selection: Binding(get: { selected.month }, set: { viewModel.selectMonth($0) })
        )
        .surfaceCard()
    }

    private func chartItem(_ summary: StatementSummary, category: TransactionCategory?) -> BankColumnChartItem<CalendarMonth> {
        let expense = summary.expense(in: category?.id)
        return BankColumnChartItem(
            summary.month,
            label: String(summary.month.title().prefix(1)),
            name: summary.month.title(),
            amounts: category == nil ? [summary.income, expense] : [expense],
            value: category == nil ? "Entradas \(text(summary.income)) · Gastos \(text(expense))" : text(expense)
        )
    }

    private var monthChoice: BankBottomSheet<some View> {
        BankBottomSheet("Qual mês?") {
            ForEach(Array((viewModel.overview?.months ?? []).reversed()), id: \.month) { summary in
                BankOptionRow(summary.month.title(), isSelected: summary.month == viewModel.selected?.month) {
                    viewModel.selectMonth(summary.month)
                    isChoosingMonth = false
                }
            }
        }
    }

    // MARK: - Mês escolhido

    private func month(_ summary: StatementSummary, of overview: YearOverview) -> some View {
        BankCard("Resumo do mês") {
            VStack(alignment: .leading, spacing: Spacing.small) {
                BankDetailRow(label: "Entradas", value: text(summary.income))
                BankDetailRow(label: "Gastos", value: text(summary.expense))
                BankDivider()
                BankDetailRow(label: "Saldo", value: text(summary.balance), isTotal: true)
                comparison(summary, of: overview)
            }
        }
    }

    private func categoryMonth(
        _ category: TransactionCategory, in summary: StatementSummary, of overview: YearOverview
    ) -> some View {
        BankCard("Resumo do mês") {
            VStack(alignment: .leading, spacing: Spacing.small) {
                BankDetailRow(label: category.name, value: text(summary.expense(in: category.id)))
                if let average = overview.averageExpense(in: category.id) {
                    BankDetailRow(label: "Média por mês", value: text(average))
                }
                comparison(summary, of: overview)
            }
        }
    }

    @ViewBuilder private func comparison(_ summary: StatementSummary, of overview: YearOverview) -> some View {
        if viewModel.isCurrentMonthSelected {
            BankText("O mês fecha em \(summary.month.lastDay.dayAndMonth).", .detail)
        } else if !hidesAmounts,
                  let difference = overview.differenceFromAverage(in: summary, categoryID: viewModel.categoryID) {
            let average = viewModel.category == nil ? "média de gastos" : "média"
            if difference == 0 {
                BankText("Igual à \(average).", .detail)
            } else {
                BankText("\(text(abs(difference))) \(difference > 0 ? "acima" : "abaixo") da \(average).", .detail)
            }
        }
    }

    private func largestSpending(of summary: StatementSummary, in overview: YearOverview) -> some View {
        BankCard("Onde mais gastou", action: BankCardAction("Ver tudo") { isShowingSpending = true }) {
            ForEach(summary.spending.prefix(5)) { item in
                BankListRow(
                    item.category.name,
                    subtitle: overview.averageExpense(in: item.id).map { "Média\u{00a0}\(text($0))" },
                    icon: item.category.icon,
                    value: text(item.amount)
                )
            }
        }
    }

    private func text(_ amount: Decimal) -> String {
        HiddenAmount.text(for: amount, isHidden: hidesAmounts)
    }
}
