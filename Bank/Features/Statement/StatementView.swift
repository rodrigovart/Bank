import BankDesignSystem
import SwiftUI

struct StatementView: View {
    @StateObject var viewModel: StatementViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.transactions.isEmpty, let error = viewModel.errorMessage {
                    BankErrorState(message: error) { await viewModel.load() }
                } else if viewModel.transactions.isEmpty, viewModel.isLoading {
                    BankLoadingState()
                } else {
                    list
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appBackground()
            .navigationTitle("Extrato")
            .toolbar { HideAmountsButton() }
            .task { await viewModel.observe() }
        }
    }

    private var list: some View {
        List {
            if viewModel.searchText.isEmpty {
                Section {
                    BankDetailRow(
                        label: "Entradas",
                        value: HiddenAmount.text(for: viewModel.summary.income, isHidden: hidesAmounts),
                        valueColor: Color.income
                    )
                    .accessibilityAmount("Entradas", viewModel.summary.income, isHidden: hidesAmounts)
                    BankDetailRow(
                        label: "Saídas",
                        value: HiddenAmount.text(for: viewModel.summary.expense, isHidden: hidesAmounts)
                    )
                    .accessibilityAmount("Saídas", viewModel.summary.expense, isHidden: hidesAmounts)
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
                    ForEach(section.transactions) {
                        TransactionRow(transaction: $0, isAmountHidden: hidesAmounts)
                    }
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
                    BankEmptyState("Nenhuma transação")
                } else {
                    ContentUnavailableView.search(text: viewModel.searchText)
                }
            }
        }
    }
}
