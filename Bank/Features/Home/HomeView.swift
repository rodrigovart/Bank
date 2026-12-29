import BankDesignSystem
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: HomeViewModel
    let onSelectTab: (AppTab) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var showingPix = false
    @State private var notice: BankNotice?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let account = viewModel.account {
                    content(account: account, transactions: viewModel.recentTransactions)
                } else if let error = viewModel.errorMessage {
                    BankErrorState(message: error) { await viewModel.load() }
                        .containerRelativeFrame(.vertical)
                } else {
                    // Os dados fictícios só dão forma ao esqueleto de carregamento.
                    content(account: SeedData.account, transactions: Array(SeedData.transactions().prefix(4)))
                        .skeleton()
                }
            }
            .appBackground()
            .notice($notice)
            .transactionDetails { notice = $0 }
            .toolbar(.hidden, for: .navigationBar)
            .task { await viewModel.observe() }
            .sheet(isPresented: $showingPix) {
                PixView(viewModel: container.makePixViewModel())
            }
        }
    }

    private func content(account: Account, transactions: [Transaction]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.large) {
            HStack {
                BankText("Olá, \(account.firstName)", .title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                NavigationLink { SettingsView() } label: { BankTappableIcon("Ajustes", icon: .settings) }
            }

            BankBalanceCard(
                "Saldo em conta",
                value: HiddenAmount.text(for: account.balance, isHidden: hidesAmounts),
                spokenValue: hidesAmounts ? HiddenAmount.accessibilityLabel : "Saldo de \(account.formattedBalance)",
                note: "Agência \(account.agency) · Conta \(account.number)",
                isHidden: $hidesAmounts
            )

            LazyVGrid(columns: actionColumns, spacing: Spacing.medium) {
                BankQuickAction(title: "Pix", icon: .transfer, isProminent: true) { showingPix = true }
                BankQuickAction(title: "Extrato", icon: .statement) { onSelectTab(.statement) }
                BankQuickAction(title: "Cartões", icon: .card) { onSelectTab(.cards) }
                BankQuickAction(title: "Crédito", icon: .credit) { onSelectTab(.credit) }
            }

            recentTransactions(transactions)
        }
        .padding(Spacing.medium)
    }

    /// Quatro atalhos lado a lado não cabem na tela com letras muito grandes.
    private var actionColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), alignment: .top), count: typeSize.isAccessibilitySize ? 2 : 4)
    }

    private func recentTransactions(_ transactions: [Transaction]) -> some View {
        BankCard("Últimas transações", action: BankCardAction("Ver todas") { onSelectTab(.statement) }) {
            if transactions.isEmpty {
                BankText("Suas movimentações vão aparecer aqui.", .detail)
            }
            ForEach(transactions) { transaction in
                NavigationLink(value: transaction.id) {
                    TransactionRow(transaction: transaction, isAmountHidden: hidesAmounts)
                        // Sem isto, o vazio entre o título e o valor não responde ao toque.
                        .contentShape(Rectangle())
                }
                // Dentro do card, o texto continua na cor dele, e não na de um link.
                .buttonStyle(.plain)
            }
        }
    }
}
