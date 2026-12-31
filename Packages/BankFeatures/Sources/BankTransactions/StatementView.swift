import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// O Extrato: os lançamentos de um mês, a busca, o detalhe e o lançamento à mão.
public struct StatementView: View {
    private let details: any TransactionRepository
    private let newTransactions: any NewTransactionRepository
    @StateObject private var viewModel: StatementViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var isChoosingMonth = false
    @State private var isAddingTransaction = false
    @State private var notice: BankNotice?

    /// - Parameters:
    ///   - repository: a lista do mês e a busca.
    ///   - details: um lançamento só, para ver, editar e apagar.
    ///   - newTransactions: o lançamento à mão.
    public init(
        repository: any StatementRepository, details: any TransactionRepository, newTransactions: any NewTransactionRepository
    ) {
        self.details = details
        self.newTransactions = newTransactions
        _viewModel = StateObject(wrappedValue: StatementViewModel(repository: repository))
    }

    public var body: some View {
        NavigationStack {
            Group {
                if viewModel.isSearching || viewModel.statement != nil {
                    list
                } else if let error = viewModel.errorMessage {
                    BankErrorState(message: error) { await viewModel.load() }
                } else {
                    BankLoadingState()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .searchable(text: $viewModel.searchText, prompt: "Buscar")
            .appBackground()
            .notice($notice)
            .navigationTitle("Extrato")
            .navigationDestination(for: Transaction.ID.self) { id in
                TransactionDetailView(viewModel: TransactionDetailViewModel(id: id, repository: details)) { notice = $0 }
            }
            .navigationDestination(isPresented: $isAddingTransaction) {
                NewTransactionView(repository: newTransactions) { notice = $0 }
            }
            .toolbar {
                // A busca procura em todos os meses: escolher um não mudaria nada.
                if !viewModel.isSearching {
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
            .task(id: viewModel.searchText) { await viewModel.search() }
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
                    isChoosingMonth = false
                    // O toque é síncrono, por isso a `Task`.
                    Task { await viewModel.selectMonth(month) }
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

            if !viewModel.isSearching {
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
                        BankText("Gastos do mês", .label)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    BankSectionTitle(summary.month.title())
                } footer: {
                    notes(summary)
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

            if viewModel.isSearching, viewModel.results?.hasMore == true {
                BankIconNote("Há mais resultados. Escreva mais para achar o que procura.", icon: .search)
                    .listRowBackground(Color.clear)
            }
        }
        .refreshable { await refresh() }
        .overlay {
            if viewModel.sections.isEmpty {
                if !viewModel.isSearching {
                    BankEmptyState("Nenhuma transação em \(viewModel.month.name())")
                } else if let error = viewModel.searchErrorMessage {
                    BankErrorState(message: error) { await viewModel.findTransactions() }
                } else if viewModel.results == nil {
                    BankLoadingState("Buscando")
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

    @ViewBuilder private func notes(_ summary: StatementSummary) -> some View {
        if summary.foreignCount > 0 || viewModel.statement?.isIncomplete == true {
            VStack(alignment: .leading, spacing: Spacing.small) {
                if summary.foreignCount > 0 {
                    BankIconNote("O que está em outra moeda ficou fora das somas.", icon: .cash)
                }
                if viewModel.statement?.isIncomplete == true {
                    BankIconNote("Parte dos nomes não pôde ser lida agora. Puxe para atualizar.", icon: .offline)
                }
            }
        }
    }

    /// Com algo na tela, a falha vira um aviso: o que já foi lido continua ali.
    private func refresh() async {
        let error: String?
        if viewModel.isSearching {
            await viewModel.findTransactions()
            // Sem resultados na tela, quem mostra o erro é ela.
            error = viewModel.results == nil ? nil : viewModel.searchErrorMessage
        } else {
            await viewModel.load()
            error = viewModel.errorMessage
        }
        if let error { notice = BankNotice(.failure, error) }
    }
}
