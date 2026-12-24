import SwiftUI

struct StatementView: View {
    @StateObject var viewModel: StatementViewModel

    var body: some View {
        NavigationStack {
            List {
                Picker("Tipo", selection: $viewModel.selectedKind) {
                    Text("Todas").tag(TransactionKind?.none)
                    ForEach(TransactionKind.allCases) { kind in
                        Text(kind.rawValue).tag(TransactionKind?.some(kind))
                    }
                }
                .pickerStyle(.segmented)

                ForEach(viewModel.filteredTransactions) { transaction in
                    TransactionRow(transaction: transaction)
                }
            }
            .appBackground()
            .searchable(text: $viewModel.searchText, prompt: "Buscar transação")
            .navigationTitle("Extrato")
            .task { await viewModel.observe() }
        }
    }
}
