import BankDesignSystem
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: HomeViewModel
    let onSelectTab: (AppTab) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var showingPix = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let account = viewModel.account {
                    content(account: account, transactions: viewModel.recentTransactions)
                } else if let error = viewModel.errorMessage {
                    ErrorStateView(message: error) { await viewModel.load() }
                        .containerRelativeFrame(.vertical)
                } else {
                    // Os dados fictícios só dão forma ao esqueleto de carregamento.
                    content(account: SeedData.account, transactions: Array(SeedData.transactions().prefix(4)))
                        .skeleton()
                }
            }
            .appBackground()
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
                Text("Olá, \(account.firstName)")
                    .textRole(.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                NavigationLink { SettingsView() } label: { TappableIcon("Ajustes", icon: .settings) }
            }

            BalanceCard(account: account, isHidden: hidesAmounts)

            LazyVGrid(columns: actionColumns, spacing: Spacing.medium) {
                QuickAction(title: "Pix", icon: .transfer, isProminent: true) { showingPix = true }
                QuickAction(title: "Extrato", icon: .statement) { onSelectTab(.statement) }
                QuickAction(title: "Cartões", icon: .card) { onSelectTab(.cards) }
                QuickAction(title: "Crédito", icon: .credit) { onSelectTab(.credit) }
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
        Card("Últimas transações", action: CardAction("Ver todas") { onSelectTab(.statement) }) {
            if transactions.isEmpty {
                Text("Suas movimentações vão aparecer aqui.").textRole(.detail)
            }
            ForEach(transactions) { transaction in
                TransactionRow(transaction: transaction, isAmountHidden: hidesAmounts)
            }
        }
    }
}
