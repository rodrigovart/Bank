import BankDesignSystem
import SwiftUI

/// O mês atual: quanto entrou, quanto saiu, para onde foi e como está cada banco.
struct HomeView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: HomeViewModel
    let onSelectTab: (AppTab) -> Void

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var isAddingTransaction = false
    @State private var isShowingBills = false
    @State private var isShowingYear = false
    @State private var isShowingSpending = false
    @State private var isShowingPix = false
    @State private var isShowingInvestments = false
    @State private var notice: BankNotice?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let overview = viewModel.overview {
                    content(overview)
                } else if let error = viewModel.errorMessage {
                    BankErrorState(message: error) { await viewModel.load() }
                        .containerRelativeFrame(.vertical)
                } else {
                    // Os dados fictícios só dão forma ao esqueleto de carregamento.
                    content(.placeholder).skeleton()
                }
            }
            .appBackground()
            .notice($notice)
            .toolbar(.hidden, for: .navigationBar)
            .task { await viewModel.observe() }
            .task { await viewModel.observeDays() }
            .navigationDestination(isPresented: $isAddingTransaction) {
                NewTransactionView(viewModel: container.makeNewTransactionViewModel()) { notice = $0 }
            }
            .navigationDestination(isPresented: $isShowingBills) {
                BillsView(viewModel: container.makeBillsViewModel())
            }
            .navigationDestination(isPresented: $isShowingYear) {
                YearView(viewModel: container.makeYearViewModel())
            }
            .navigationDestination(isPresented: $isShowingSpending) {
                if let overview = viewModel.overview { SpendingView(summary: overview.summary) }
            }
            .sheet(isPresented: $isShowingPix) {
                PixView(viewModel: container.makePixViewModel())
            }
            .bottomSheet(isPresented: $isShowingInvestments) { investmentsSheet }
        }
    }

    private func content(_ overview: MonthOverview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            HStack {
                BankText(overview.summary.month.title(), .title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                NavigationLink { SettingsView() } label: { BankTappableIcon("Ajustes", icon: .settings) }
            }
            balance(overview.summary)
            shortcuts
            accounts(overview)
            investments
            if !overview.openInvoices.isEmpty { invoices(overview) }
            spending(overview.summary)
        }
        .padding(Spacing.medium)
    }

    private func balance(_ summary: StatementSummary) -> some View {
        BankBalanceCard("Saldo do mês", value: text(summary.balance), isHidden: $hidesAmounts) {
            BankDivider()
            BankAdaptiveRow {
                BankFlowTotal("Entradas", value: text(summary.income), direction: .incoming)
                BankFlowTotal("Gastos", value: text(summary.expense), direction: .outgoing)
            }
        }
    }

    private var shortcuts: some View {
        BankQuickActionGrid {
            BankQuickAction(title: "Lançar", icon: .add, isProminent: true) { isAddingTransaction = true }
            BankQuickAction(title: "Contas fixas", icon: .recurring) { isShowingBills = true }
            BankQuickAction(title: "Ano", icon: .chart) { isShowingYear = true }
            BankQuickAction(title: "Pix", icon: .transfer) { isShowingPix = true }
        }
    }

    private func accounts(_ overview: MonthOverview) -> some View {
        BankCard("Saldo nos bancos") {
            ForEach(overview.accounts) { account in
                BankListRow(
                    account.institution,
                    // Quando não cabe em uma linha, o número não se separa de "Conta".
                    subtitle: "Agência \(account.agency)\u{00a0}· Conta\u{00a0}\(account.number)",
                    badge: .bank(account.institution),
                    value: text(account.balance),
                    spokenSubtitle: "Agência \(account.agency), conta \(account.number)"
                )
            }
            if overview.accounts.count > 1 { total(overview.accountsTotal) }
        }
    }

    private var investments: some View {
        Button { isShowingInvestments = true } label: {
            BankListRow("Investimentos", subtitle: "Em desenvolvimento", badge: .icon(.chart), showsDisclosure: true)
        }
        .buttonStyle(.plain)
        .surfaceCard()
    }

    private var investmentsSheet: BankBottomSheet<some View> {
        BankBottomSheet(
            "Em desenvolvimento",
            icon: .chart,
            message: "A área de investimentos chega em uma próxima versão do Bank."
        ) {
            Button("Entendi") { isShowingInvestments = false }.buttonStyle(.primary)
        }
    }

    private func invoices(_ overview: MonthOverview) -> some View {
        BankCard("Faturas abertas", action: BankCardAction("Ver faturas") { onSelectTab(.cards) }) {
            ForEach(overview.openInvoices) { card in
                BankListRow(
                    card.source.name,
                    subtitle: "Final \(card.lastDigits)",
                    badge: .bank(card.institution),
                    value: text(card.invoiceAmount)
                )
            }
            if overview.openInvoices.count > 1 { total(overview.invoicesTotal) }
        }
    }

    private func total(_ amount: Decimal) -> some View {
        VStack(spacing: Spacing.small) {
            BankDivider()
            BankDetailRow(label: "Total", value: text(amount), isTotal: true)
        }
    }

    @ViewBuilder private func spending(_ summary: StatementSummary) -> some View {
        if summary.spending.isEmpty {
            BankCard("Para onde foi") {
                BankText("Os gastos de \(summary.month.name()) vão aparecer aqui.", .detail)
            }
        } else {
            BankCard("Para onde foi", action: BankCardAction("Ver tudo") { isShowingSpending = true }) {
                BankDonutChart("Gastos", total: text(summary.expense), items: slices(of: summary))
            }
        }
    }

    private func slices(of summary: StatementSummary) -> [BankDonutChartItem] {
        let restName = "Outras"
        let division = summary.largestSpending(restName: restName)
        let largest = division.largest.map {
            BankDonutChartItem($0.category.name, icon: $0.category.icon, amount: $0.amount, value: text($0.amount))
        }
        guard division.rest > 0 else { return largest }
        return largest + [BankDonutChartItem(restName, icon: .other, amount: division.rest, value: text(division.rest))]
    }

    private func text(_ amount: Decimal) -> String {
        HiddenAmount.text(for: amount, isHidden: hidesAmounts)
    }
}

private extension MonthOverview {
    static let placeholder = MonthOverview(
        transactions: SeedData.placeholders,
        accounts: [SeedData.account, SeedData.secondAccount],
        cards: SeedData.cards
    )
}
