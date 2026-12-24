import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: HomeViewModel
    let onSelectTab: (AppTab) -> Void

    @AppStorage("hidesAmounts") private var hidesAmounts = false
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
                        .redacted(reason: .placeholder)
                        .disabled(true)
                        .accessibilityHidden(true)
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
            Text("Olá, \(account.firstName)")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            BalanceCard(account: account, isHidden: $hidesAmounts)

            HStack(alignment: .top) {
                QuickAction(title: "Pix", systemImage: "arrow.left.arrow.right", isProminent: true) { showingPix = true }
                QuickAction(title: "Extrato", systemImage: "list.bullet.rectangle") { onSelectTab(.statement) }
                QuickAction(title: "Cartões", systemImage: "creditcard") { onSelectTab(.cards) }
                QuickAction(title: "Crédito", systemImage: "percent") { onSelectTab(.credit) }
            }

            recentTransactions(transactions)
        }
        .padding(Spacing.medium)
    }

    private func recentTransactions(_ transactions: [Transaction]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack {
                Text("Últimas transações")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { onSelectTab(.statement) } label: {
                    Text("Ver todas")
                        .font(.subheadline.weight(.medium))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
            if transactions.isEmpty {
                Text("Suas movimentações vão aparecer aqui.")
                    .font(.subheadline)
                    .foregroundStyle(Color(.textSecondary))
            }
            ForEach(transactions) { transaction in
                TransactionRow(transaction: transaction, isAmountHidden: hidesAmounts)
            }
        }
        .surfaceCard()
    }
}
