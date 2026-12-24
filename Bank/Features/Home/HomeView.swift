import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: HomeViewModel
    @State private var showingPix = false
    @State private var showingStatement = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if viewModel.isLoading && viewModel.account == nil {
                        ProgressView("Carregando...")
                            .frame(maxWidth: .infinity)
                    } else if let account = viewModel.account {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Olá, \(account.holderName)")
                                .font(.headline)
                            Text("Saldo em conta")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(account.formattedBalance)
                                .font(.largeTitle.bold())
                        }

                        HStack(spacing: 12) {
                            Button("Pix") { showingPix = true }
                                .buttonStyle(.borderedProminent)
                            Button("Extrato") { showingStatement = true }
                                .buttonStyle(.bordered)
                        }

                        Text("Últimas transações")
                            .font(.headline)
                        ForEach(viewModel.recentTransactions) { transaction in
                            TransactionRow(transaction: transaction)
                        }
                    }

                    if let error = viewModel.errorMessage {
                        Text(error).foregroundStyle(.red)
                    }
                }
                .padding()
            }
            .navigationTitle("Bank")
            .task { await viewModel.observe() }
            .sheet(isPresented: $showingPix) {
                PixView(viewModel: container.makePixViewModel())
            }
            .sheet(isPresented: $showingStatement) {
                StatementView(viewModel: container.makeStatementViewModel())
            }
        }
    }
}
