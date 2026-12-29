import BankDesignSystem
import SwiftUI

struct StatementView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: StatementViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var isChoosingMonth = false
    @State private var isAddingTransaction = false
    @State private var notice: BankNotice?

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
            .notice($notice)
            .navigationTitle("Extrato")
            .transactionDetails { notice = $0 }
            .navigationDestination(isPresented: $isAddingTransaction) {
                NewTransactionView(viewModel: container.makeNewTransactionViewModel()) { notice = $0 }
            }
            .toolbar {
                // A busca procura em todos os meses: escolher um não mudaria nada.
                if viewModel.searchText.isEmpty {
                    // Do outro lado: "Dezembro de 2025" e mais dois botões não cabem juntos em um iPhone pequeno.
                    // Sem `fixedSize`, deste lado o iOS deixa só a largura de um ícone.
                    ToolbarItem(placement: .topBarLeading) { monthButton.fixedSize() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    BankVisibilityToggle(isHidden: $hidesAmounts)
                    Button { isAddingTransaction = true } label: { BankTappableIcon("Novo lançamento", icon: .add) }
                }
            }
            .bottomSheet(isPresented: $isChoosingMonth) { monthChoice }
            .task { await viewModel.observe() }
        }
    }

    private var kindOptions: [BankPickerOption<TransactionKind?>] {
        [BankPickerOption(nil, "Todas")] + TransactionKind.allCases.map { BankPickerOption($0, $0.rawValue) }
    }

    private var institutionOptions: [BankPickerOption<String?>] {
        [BankPickerOption(nil, "Todos")] + viewModel.institutions.map { BankPickerOption($0, $0) }
    }

    private var monthButton: some View {
        BankPickerButton(
            "Mês", value: viewModel.month.title(), icon: .calendar, spokenValue: viewModel.month.name()
        ) { isChoosingMonth = true }
    }

    private var monthChoice: BankBottomSheet<some View> {
        BankBottomSheet("Qual mês?") {
            ForEach(viewModel.availableMonths) { month in
                BankOptionRow(month.title(), isSelected: month == viewModel.month) {
                    viewModel.selectMonth(month)
                    isChoosingMonth = false
                }
            }
        }
    }

    private var list: some View {
        // Lido uma vez só: cada leitura refaz as somas do mês.
        let summary = viewModel.summary
        return List {
            // Com um banco só, não há o que escolher.
            if institutionOptions.count > 2 {
                BankChipPicker("Banco", selection: $viewModel.institution, options: institutionOptions)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            if viewModel.searchText.isEmpty {
                Section {
                    BankDetailRow(
                        label: "Entradas",
                        value: HiddenAmount.text(for: summary.income, isHidden: hidesAmounts),
                        valueColor: Color.income
                    )
                    BankDetailRow(
                        label: "Saídas",
                        value: HiddenAmount.text(for: summary.expense, isHidden: hidesAmounts)
                    )
                    NavigationLink {
                        SpendingView(summary: summary)
                    } label: {
                        BankText("Gastos por categoria", .label)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    BankSectionTitle(summary.month.title())
                }
                .font(.subheadline)
                .listRowBackground(Color.surface)
            }

            BankSegmentedPicker("Tipo", selection: $viewModel.selectedKind, options: kindOptions)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            ForEach(viewModel.sections) { section in
                Section {
                    ForEach(section.transactions) { transaction in
                        NavigationLink(value: transaction.id) {
                            TransactionRow(transaction: transaction, isAmountHidden: hidesAmounts)
                        }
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
                    BankEmptyState("Nenhuma transação em \(viewModel.month.name())")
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
