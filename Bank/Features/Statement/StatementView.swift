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
            .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
            .task { await viewModel.observe() }
        }
    }

    private var kindOptions: [BankPickerOption<TransactionKind?>] {
        [BankPickerOption(nil, "Todas")] + TransactionKind.allCases.map { BankPickerOption($0, $0.rawValue) }
    }

    private var list: some View {
        // Lido uma vez só: cada leitura refaz as somas do mês.
        let summary = viewModel.summary
        return List {
            if viewModel.searchText.isEmpty {
                Section {
                    BankDetailRow(
                        label: "Entradas",
                        value: HiddenAmount.text(for: summary.income, isHidden: hidesAmounts),
                        valueColor: Color.income
                    )
                    .accessibilityAmount("Entradas", summary.income, isHidden: hidesAmounts)
                    BankDetailRow(
                        label: "Saídas",
                        value: HiddenAmount.text(for: summary.expense, isHidden: hidesAmounts)
                    )
                    .accessibilityAmount("Saídas", summary.expense, isHidden: hidesAmounts)
                    NavigationLink {
                        SpendingView(summary: summary)
                    } label: {
                        BankText("Gastos por categoria", .label)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    BankSectionTitle(summary.monthName.localizedCapitalized)
                }
                .font(.subheadline)
                .listRowBackground(Color.surface)
            }

            BankSegmentedPicker("Tipo", selection: $viewModel.selectedKind, options: kindOptions)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            ForEach(viewModel.sections) { section in
                Section {
                    ForEach(section.transactions) {
                        TransactionRow(transaction: $0, isAmountHidden: hidesAmounts)
                    }
                } header: {
                    BankSectionTitle(section.title())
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
                    BankEmptyState(
                        "Nenhum resultado para “\(viewModel.searchText)”",
                        icon: .search,
                        message: "Confira a escrita ou busque por outro nome."
                    )
                }
            }
        }
    }
}
