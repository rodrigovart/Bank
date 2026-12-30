import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// O mês atual: quanto entrou, quanto saiu, para onde foi e como está cada banco.
public struct HomeView<Destination: View>: View {
    @StateObject private var viewModel: HomeViewModel
    private let onShowBanks: () -> Void
    private let destination: (HomeDestination) -> Destination

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var isAddingTransaction = false
    @State private var isShowingBills = false
    @State private var isShowingYear = false
    @State private var isShowingSpending = false
    @State private var isShowingInvestments = false
    @State private var notice: BankNotice?

    /// - Parameters:
    ///   - onShowBanks: a pessoa quer ver as faturas, que ficam na aba Bancos.
    ///   - destination: cria a tela pedida.
    public init(
        repository: any HomeRepository,
        onShowBanks: @escaping () -> Void,
        @ViewBuilder destination: @escaping (HomeDestination) -> Destination
    ) {
        _viewModel = StateObject(wrappedValue: HomeViewModel(repository: repository))
        self.onShowBanks = onShowBanks
        self.destination = destination
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    header
                    if let overview = viewModel.overview {
                        content(overview)
                    } else if let error = viewModel.errorMessage {
                        BankErrorState(message: error) { await viewModel.load() }
                            .containerRelativeFrame(.vertical) { height, _ in height * 0.7 }
                    } else {
                        // Os dados fictícios só dão forma ao esqueleto de carregamento.
                        content(.placeholder).skeleton()
                    }
                }
                .padding(Spacing.medium)
            }
            .refreshable { await refresh() }
            .appBackground()
            .notice($notice)
            .toolbar(.hidden, for: .navigationBar)
            .task { await viewModel.observe() }
            .task { await viewModel.observeDays() }
            .navigationDestination(isPresented: $isAddingTransaction) {
                destination(.newTransaction { notice = $0 })
            }
            .navigationDestination(isPresented: $isShowingBills) {
                destination(.bills)
            }
            .navigationDestination(isPresented: $isShowingYear) {
                destination(.year)
            }
            .navigationDestination(isPresented: $isShowingSpending) {
                if let summary = viewModel.overview?.summary { SpendingView(summary: summary) }
            }
            .bottomSheet(isPresented: $isShowingInvestments) { investmentsSheet }
        }
    }

    /// Fica até quando nada pôde ser lido: é pelos Ajustes que a pessoa conecta o iPhone ao servidor.
    private var header: some View {
        HStack {
            BankText((viewModel.overview?.month ?? CalendarMonth(containing: Date())).title(), .title)
                .frame(maxWidth: .infinity, alignment: .leading)
            NavigationLink { destination(.settings) } label: { BankTappableIcon("Ajustes", icon: .settings) }
        }
    }

    private func content(_ overview: MonthOverview) -> some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            if let summary = overview.summary {
                balance(summary)
            } else {
                unavailable("Saldo do mês", "Os lançamentos não puderam ser lidos agora.")
            }
            shortcuts
            if let banks = overview.banks {
                accounts(banks)
            } else {
                unavailable("Saldo nos bancos", "Os bancos não puderam ser lidos agora.")
            }
            investments
            if let banks = overview.banks, !banks.invoices.isEmpty { invoices(banks) }
            if let summary = overview.summary { spending(summary) }
            if overview.isIncomplete {
                BankIconNote("Parte dos dados não pôde ser lida agora. Puxe para atualizar.", icon: .offline)
            }
        }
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
            BankQuickAction(title: "Faturas", icon: .card) { onShowBanks() }
        }
    }

    /// Nunca um zero no lugar do que não foi lido.
    private func unavailable(_ title: String, _ message: String) -> some View {
        BankCard(title) {
            BankText(message, .detail)
            // `Task` porque a ação do botão não é assíncrona. Ela termina com a leitura, e só há uma por vez.
            Button("Tentar novamente") { Task { await refresh() } }
                .buttonStyle(.text)
                .disabled(viewModel.isLoading)
        }
    }

    private func accounts(_ banks: BanksOverview) -> some View {
        BankCard("Saldo nos bancos") {
            if banks.accounts.isEmpty { BankText("Nenhuma conta conectada.", .detail) }
            ForEach(banks.accounts) { account in
                BankListRow(
                    account.bank,
                    subtitle: account.name,
                    badge: .bank(account.bank),
                    value: HiddenAmount.text(for: account.amount, currency: account.currency, isHidden: hidesAmounts)
                )
            }
            if banks.accounts.count > 1 { total(banks.total) }
            if !banks.outdatedBanks.isEmpty {
                BankIconNote("Saldo da última leitura: \(banks.outdatedBanks.formatted(.list(type: .and).locale(Locale(identifier: "pt_BR")))).", icon: .offline)
            }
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

    private func invoices(_ banks: BanksOverview) -> some View {
        BankCard("Próximas faturas", action: BankCardAction("Ver faturas") { onShowBanks() }) {
            ForEach(banks.invoices) { invoice in
                BankListRow(
                    "Cartão \(invoice.bank)",
                    subtitle: [invoice.cardName, invoice.dueDate.map { "Vence em\u{00a0}\($0.dayAndMonth)" }]
                        .compactMap { $0 }.joined(separator: "\u{00a0}· "),
                    badge: .bank(invoice.bank),
                    value: HiddenAmount.text(for: invoice.amount, currency: invoice.currency, isHidden: hidesAmounts)
                )
            }
            if banks.invoices.count > 1 { total(banks.invoicesTotal) }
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

    /// Com o mês na tela, a falha vira um aviso: o que já foi lido continua ali.
    private func refresh() async {
        await viewModel.load()
        if viewModel.overview != nil, let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
    }

    private func text(_ amount: Decimal) -> String {
        HiddenAmount.text(for: amount, isHidden: hidesAmounts)
    }
}

private extension MonthOverview {
    static let placeholder = MonthOverview(
        month: CalendarMonth(containing: Date()),
        summary: StatementSummary(
            month: CalendarMonth(containing: Date()), income: 1_000, expense: 1_000,
            spending: [TransactionCategory.groceries, .rent, .health].map { CategorySpending(category: $0, amount: 100) },
            spendingBySource: []
        ),
        banks: BanksOverview(
            total: 1_000,
            accounts: (0..<2).map { _ in AccountBalance(id: UUID(), bank: "Banco", name: "Conta", amount: 1_000) },
            invoices: [CardInvoice(id: UUID(), bank: "Banco", cardName: "Cartão", amount: 1_000)]
        )
    )
}
