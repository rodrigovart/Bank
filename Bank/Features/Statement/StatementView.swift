import BankDesignSystem
import SwiftUI

struct StatementView: View {
    @StateObject var viewModel: StatementViewModel

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.transactions.isEmpty, let error = viewModel.errorMessage {
                    ErrorStateView(message: error) { await viewModel.load() }
                } else if viewModel.transactions.isEmpty, viewModel.isLoading {
                    ProgressView("Carregando...")
                } else {
                    list
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appBackground()
            .navigationTitle("Extrato")
            .task { await viewModel.observe() }
        }
    }

    private var list: some View {
        List {
            if viewModel.searchText.isEmpty {
                Section {
                    DetailRow(
                        label: "Entradas",
                        value: CurrencyFormatter.string(from: viewModel.summary.income),
                        valueColor: Color.income
                    )
                    DetailRow(label: "Saídas", value: CurrencyFormatter.string(from: viewModel.summary.expense))
                    NavigationLink {
                        SpendingView(summary: viewModel.summary)
                    } label: {
                        Text("Gastos por categoria")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    Text("Últimos 30 dias").sectionCaption()
                }
                .font(.subheadline)
                .listRowBackground(Color.surface)
            }

            Picker("Tipo", selection: $viewModel.selectedKind) {
                Text("Todas").tag(TransactionKind?.none)
                ForEach(TransactionKind.allCases) { kind in
                    Text(kind.rawValue).tag(TransactionKind?.some(kind))
                }
            }
            .pickerStyle(.segmented)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            ForEach(viewModel.sections) { section in
                Section {
                    ForEach(section.transactions) { TransactionRow(transaction: $0) }
                } header: {
                    Text(section.title()).sectionCaption()
                }
                .listRowBackground(Color.surface)
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "Buscar")
        .overlay {
            if viewModel.sections.isEmpty {
                if viewModel.searchText.isEmpty {
                    ContentUnavailableView("Nenhuma transação", systemImage: "tray")
                } else {
                    ContentUnavailableView.search(text: viewModel.searchText)
                }
            }
        }
    }
}
