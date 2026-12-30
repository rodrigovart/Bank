import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// As contas e os cartões, um bloco para cada banco.
public struct BanksView: View {
    @StateObject private var viewModel: BanksViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var notice: BankNotice?

    public init(repository: any BanksRepository) {
        _viewModel = StateObject(wrappedValue: BanksViewModel(repository: repository))
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                if let overview = viewModel.overview {
                    content(overview)
                } else if let error = viewModel.errorMessage {
                    BankErrorState(message: error) { await viewModel.load() }
                        .containerRelativeFrame(.vertical)
                } else {
                    BankLoadingState()
                        .containerRelativeFrame(.vertical)
                }
            }
            .refreshable { await refresh() }
            .appBackground()
            .notice($notice)
            .navigationTitle("Bancos")
            .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
            .task { await viewModel.observe() }
        }
    }

    @ViewBuilder private func content(_ overview: ConnectedBanks) -> some View {
        if overview.banks.isEmpty {
            BankEmptyState("Nenhum banco conectado", icon: .bank, message: "Os bancos que você conectar no servidor vão aparecer aqui.")
                .containerRelativeFrame(.vertical)
        } else {
            VStack(alignment: .leading, spacing: Spacing.large) {
                BankBalanceCard("Saldo nos bancos", value: text(overview.total)) {
                    BankDetailRow(
                        label: overview.isIncomplete ? "Próximas faturas lidas" : "Próximas faturas",
                        value: text(overview.invoicesTotal)
                    )
                }
                ForEach(overview.banks) { section($0, isIncomplete: overview.isIncomplete) }
                BankIconNote("O Bank só lê os seus dados. Não dá para fazer Pix nem bloquear cartão.", icon: .locked)
            }
            .padding(Spacing.medium)
        }
    }

    private func section(_ bank: ConnectedBank, isIncomplete: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            BankListRow(
                bank.name,
                subtitle: bank.stateText(),
                subtitleColor: bank.state == .needsReconnection ? .danger : nil,
                badge: .bank(bank.name)
            )
            ForEach(bank.accounts) { account in
                BankListRow(account.name, subtitle: "Saldo da conta", badge: nil, value: text(account.amount, account.currency))
            }
            ForEach(bank.cards) { card in
                BankDivider()
                self.card(card, isIncomplete: isIncomplete)
            }
        }
        .surfaceCard()
    }

    @ViewBuilder private func card(_ card: CardStatus, isIncomplete: Bool) -> some View {
        BankListRow(
            card.name, subtitle: invoiceText(card.invoice, isIncomplete: isIncomplete), badge: nil,
            value: card.invoice.map { text($0.amount, $0.currency) }
        )
        if let limit = card.limit, let used = card.usedLimit {
            // A barra mostraria quanto do limite já foi usado.
            if !hidesAmounts, let fraction = card.usedLimitFraction { BankProgressBar("Limite usado", fraction: fraction) }
            BankDetailRow(label: "Limite usado", value: text(used, card.currency))
            BankDetailRow(label: "Limite total", value: text(limit, card.currency))
        }
    }

    private func invoiceText(_ invoice: CardInvoice?, isIncomplete: Bool) -> String {
        guard let invoice else { return isIncomplete ? "A fatura não pôde ser lida agora" : "Nenhuma fatura fechada" }
        return invoice.dueDate.map { "Próxima fatura, vence em \($0.dayAndMonth)" } ?? "Próxima fatura"
    }

    /// Com os bancos na tela, a falha vira um aviso: o que já foi lido continua ali.
    private func refresh() async {
        await viewModel.load()
        if viewModel.overview != nil, let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
    }

    private func text(_ amount: Decimal, _ currency: String = CurrencyFormatter.realCode) -> String {
        HiddenAmount.text(for: amount, currency: currency, isHidden: hidesAmounts)
    }
}
