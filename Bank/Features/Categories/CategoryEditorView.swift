import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

struct CategoryEditorView: View {
    @StateObject var viewModel: CategoryEditorViewModel
    /// A tela fecha quando dá certo: quem conta o resultado é a lista.
    let onFinish: (BankNotice) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var notice: BankNotice?

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                BankIconBadge(viewModel.symbol.icon)
                BankInputField("Nome", text: $viewModel.name, error: viewModel.nameError)
                    .submitLabel(.done)
                BankCard("Limite por mês") {
                    BankAmountField("Limite por mês", amount: $viewModel.monthlyLimit)
                    BankText("Deixe zerado para não ter limite.", .detail)
                }
                BankCard("Ícone") {
                    BankIconPicker("Ícone", selection: $viewModel.symbol, options: symbols) { $0.icon }
                }
                if !viewModel.isNew { deletion }
            }
            .padding(Spacing.medium)
        }
        .scrollDismissesKeyboard(.interactively)
        .disabled(viewModel.isWorking)
        .bottomBar {
            Button("Salvar") { run { await viewModel.save() } }
                .buttonStyle(.primary)
                .buttonLoading(viewModel.isWorking)
        }
        .appBackground()
        .notice($notice)
        .navigationTitle(viewModel.isNew ? "Nova categoria" : "Editar categoria")
        .navigationBarTitleDisplayMode(.inline)
        .bottomSheet(isPresented: isAskingToDelete) { deletionSheet }
    }

    private var symbols: [BankPickerOption<CategorySymbol>] {
        CategorySymbol.allCases.map { BankPickerOption($0, $0.title) }
    }

    @ViewBuilder private var deletion: some View {
        if viewModel.isRequired {
            BankText("Esta categoria não pode ser apagada: ela recebe o que ainda não tem lugar.", .detail)
        } else {
            Button(role: .destructive) { run { await viewModel.prepareDeletion() } } label: {
                Label("Apagar categoria", icon: .delete)
            }
                .buttonStyle(.text)
        }
    }

    private var isAskingToDelete: Binding<Bool> {
        Binding(get: { viewModel.deletion != nil }, set: { if !$0 { viewModel.cancelDeletion() } })
    }

    private var deletionSheet: BankBottomSheet<some View> {
        let deletion = viewModel.deletion
        let count = deletion?.transactionCount ?? 0
        return BankBottomSheet("Apagar categoria", icon: .delete, message: message(count)) {
            if count > 0 {
                ForEach(deletion?.destinations ?? []) { category in
                    BankOptionRow(category.name, icon: category.icon, isSelected: false) {
                        run { await viewModel.delete(movingTransactionsTo: category.id) }
                    }
                }
            } else {
                Button("Apagar", role: .destructive) { run { await viewModel.delete() } }.buttonStyle(.primary)
            }
            Button("Cancelar") { viewModel.cancelDeletion() }.buttonStyle(.secondary)
        }
    }

    private func message(_ count: Int) -> String {
        switch count {
        case 0: "Nenhum lançamento usa esta categoria."
        case 1: "Ela tem 1 lançamento. Escolha para qual categoria ele vai, e esta é apagada em seguida."
        default: "Ela tem \(count) lançamentos. Escolha para qual categoria eles vão, e esta é apagada em seguida."
        }
    }

    /// O toque do botão é síncrono, por isso a `Task`.
    private func run(_ action: @escaping () async -> CategoryEditResult?) {
        Task {
            switch await action() {
            case .saved: finish("Categoria salva")
            case .deleted: finish("Categoria apagada")
            case .failed(let message): notice = BankNotice(.failure, message)
            case nil: break
            }
        }
    }

    private func finish(_ message: String) {
        onFinish(BankNotice(.success, message))
        dismiss()
    }
}

#Preview {
    NavigationStack {
        CategoryEditorView(viewModel: AppContainer().makeCategoryEditorViewModel(category: .entertainment)) { _ in }
    }
}
