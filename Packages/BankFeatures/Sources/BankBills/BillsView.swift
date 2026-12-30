import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// As contas fixas do mês. É a entrada do módulo: o resto dele não aparece para o app.
public struct BillsView: View {
    private let repository: any BillRepository
    private let options: any NewTransactionRepository
    @StateObject private var viewModel: BillsViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var notice: BankNotice?

    /// - Parameter options: as categorias e as origens que a pessoa pode escolher em uma conta.
    public init(repository: any BillRepository, options: any NewTransactionRepository) {
        self.repository = repository
        self.options = options
        _viewModel = StateObject(wrappedValue: BillsViewModel(repository: repository))
    }

    public var body: some View {
        Group {
            if let overview = viewModel.overview {
                content(overview)
            } else if let error = viewModel.errorMessage {
                BankErrorState(message: error) { await viewModel.load() }
            } else {
                BankLoadingState()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
        .notice($notice)
        .navigationTitle("Contas fixas")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            NavigationLink { editor(for: nil) } label: { BankTappableIcon("Nova conta fixa", icon: .add) }
        }
        .task { await viewModel.observe() }
        .task { await viewModel.observeDays() }
    }

    private func content(_ overview: BillsOverview) -> some View {
        let bills = overview.bills
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                if bills.count > 0 {
                    summary(bills)
                } else {
                    BankEmptyState(
                        "Nenhuma conta fixa",
                        icon: .recurring,
                        message: "Cadastre o que se repete todo mês, como o aluguel, para saber quanto falta pagar."
                    )
                }
                if let suggestion = overview.suggestion { question(suggestion) }
                if overview.isIncomplete {
                    BankIconNote("Parte dos nomes não pôde ser lida agora. Puxe para atualizar.", icon: .offline)
                }
                section("A pagar", bills.pending)
                section("Pagas", bills.paid)
                if bills.count > 0 {
                    BankIconNote(
                        "Quando o pagamento aparece no Extrato com o mesmo nome, o app marca sozinho. "
                            + "Se você tocar no círculo, ele lança o gasto por você.",
                        icon: .recurring
                    )
                }
            }
            .padding(Spacing.medium)
        }
        .disabled(viewModel.isWorking)
        .refreshable {
            await viewModel.load()
            // O que já foi lido continua na tela.
            if let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
        }
    }

    private func summary(_ bills: MonthBills) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            BankHighlightedValue(label: "Falta pagar em \(bills.month.name())", value: text(bills.pendingTotal))
            BankProgressBar("Contas pagas", fraction: bills.paidFraction)
            BankText("\(bills.paid.count) de \(bills.count) pagas · total \(text(bills.total))", .caption)
        }
        .surfaceCard()
    }

    private func question(_ suggestion: BillSuggestion) -> some View {
        let bill = suggestion.bill
        return BankQuestionCard(
            "\(bill.name) é conta fixa?",
            message: "\(text(bill.amount, currency: bill.currency)) por volta do dia \(bill.dueDay), há \(suggestion.monthCount) meses",
            badge: .icon(.recurring),
            confirm: BankCardAction("Adicionar") { run(success: "Conta fixa adicionada") { await viewModel.acceptSuggestion() } },
            decline: BankCardAction("Não é") { run { await viewModel.declineSuggestion() } }
        )
    }

    @ViewBuilder private func section(_ title: String, _ items: [MonthBill]) -> some View {
        if !items.isEmpty {
            BankCard(title) {
                ForEach(items) { item in
                    HStack(spacing: Spacing.small) {
                        NavigationLink { editor(for: item.bill) } label: { row(item) }.buttonStyle(.plain)
                        BankCheckButton("\(item.bill.name) paga", isOn: isPaid(item))
                    }
                }
            }
        }
    }

    private func row(_ item: MonthBill) -> some View {
        let isOverdue = !item.isPaid && viewModel.dueStatus(of: item) == .overdue
        return BankListRow(
            item.bill.name,
            subtitle: [when(item), item.bill.source?.name].compactMap { $0 }.joined(separator: "\u{00a0}· "),
            subtitleColor: isOverdue ? .danger : nil,
            badge: .icon(item.bill.category.icon),
            value: text(item.amount, currency: item.currency)
        )
    }

    /// Só o dia: o mês está no começo da tela. O espaço fixo não deixa o número sozinho na outra linha.
    private func when(_ item: MonthBill) -> String {
        if let payment = item.payment { return "Paga dia\u{00a0}\(payment.date.dayNumber)" }
        return switch viewModel.dueStatus(of: item) {
        case .overdue: "Venceu dia\u{00a0}\(item.dueDate.dayNumber)"
        case .today: "Vence hoje"
        case .soon(days: 1): "Vence amanhã"
        case .soon(let days): "Vence em \(days) dias"
        case .later: "Vence dia\u{00a0}\(item.dueDate.dayNumber)"
        }
    }

    private func editor(for bill: RecurringBill?) -> some View {
        BillEditorView(viewModel: BillEditorViewModel(bill: bill, repository: repository, options: options)) { notice = $0 }
    }

    private func isPaid(_ item: MonthBill) -> Binding<Bool> {
        Binding(get: { item.isPaid }, set: { isPaid in run { await viewModel.setPaid(isPaid, item) } })
    }

    /// O toque do botão é síncrono, por isso a `Task`.
    private func run(success: String? = nil, _ action: @escaping () async -> String?) {
        Task {
            if let error = await action() {
                notice = BankNotice(.failure, error)
            } else if let success {
                notice = BankNotice(.success, success)
            }
        }
    }

    private func text(_ amount: Decimal, currency: String = CurrencyFormatter.realCode) -> String {
        HiddenAmount.text(for: amount, currency: currency, isHidden: hidesAmounts)
    }
}
