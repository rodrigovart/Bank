import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// O lançamento à mão. O Extrato e o Início abrem.
public struct NewTransactionView: View {
    @StateObject private var viewModel: NewTransactionViewModel
    /// A tela fecha quando dá certo: quem conta o resultado é a de trás.
    private let onFinish: (BankNotice) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var notice: BankNotice?

    public init(repository: any NewTransactionRepository, onFinish: @escaping (BankNotice) -> Void) {
        _viewModel = StateObject(wrappedValue: NewTransactionViewModel(repository: repository))
        self.onFinish = onFinish
    }

    public var body: some View {
        Group {
            if let options = viewModel.options {
                form(options)
            } else if let error = viewModel.errorMessage {
                BankErrorState(message: error) { await viewModel.load() }
            } else {
                BankLoadingState()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
        .notice($notice)
        .navigationTitle("Novo lançamento")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
    }

    private func form(_ options: NewTransactionOptions) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Spacing.large) {
                    BankSegmentedPicker("Tipo", selection: $viewModel.kind, options: [
                        BankPickerOption(.expense, "Gasto"), BankPickerOption(.income, "Entrada"),
                    ])
                    .id(Self.top)
                    BankCard("Valor") {
                        BankAmountField("Valor", amount: $viewModel.amount)
                        if let error = viewModel.amountError { BankInlineError(message: error) }
                    }
                    BankInputField("Nome", text: $viewModel.title, error: viewModel.titleError)
                        .submitLabel(.done)
                    if viewModel.kind == .expense { category(options.categories) }
                    source
                    BankCard("Quando") {
                        BankStepper(
                            viewModel.dayTitle, badge: .icon(.calendar), value: $viewModel.dayOffset, in: NewTransactionViewModel.days
                        )
                    }
                    if viewModel.kind == .expense {
                        BankToggle(
                            "Repete todo mês", note: "Entra também nas contas fixas", isOn: $viewModel.repeatsMonthly
                        )
                        .surfaceCard()
                    }
                    BankText(
                        "Use para dinheiro vivo ou para o que o banco não traz. O saldo do banco não muda.", .caption
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(Spacing.medium)
            }
            .scrollDismissesKeyboard(.interactively)
            .disabled(viewModel.isSaving)
            .bottomBar {
                Button("Salvar lançamento") { save(showingErrorsWith: proxy) }
                    .buttonStyle(.primary)
                    .buttonLoading(viewModel.isSaving)
            }
        }
    }

    private static let top = "topo"

    private func category(_ categories: [TransactionCategory]) -> some View {
        BankCard("Categoria") {
            BankIconChipPicker(
                "Categoria",
                selection: $viewModel.categoryID,
                options: categories.map { BankPickerOption($0.id, $0.name) }
            ) { id in
                (categories.first { $0.id == id } ?? .other).icon
            }
        }
    }

    private var source: some View {
        let title = viewModel.kind == .expense ? "De onde saiu" : "Onde entrou"
        return BankCard(title) {
            BankIconChipPicker(
                title,
                selection: $viewModel.sourceID,
                options: viewModel.sources.map { BankPickerOption($0.id, $0.name) }
            ) { id in
                (viewModel.sources.first { $0.id == id } ?? .cash).icon
            }
        }
    }

    /// O toque do botão é síncrono, por isso a `Task`.
    private func save(showingErrorsWith proxy: ScrollViewProxy) {
        Task {
            switch await viewModel.save() {
            case .saved:
                onFinish(BankNotice(.success, "Lançamento salvo"))
                dismiss()
            // Os campos ficam no começo, e o botão se alcança do fim.
            case .invalid: proxy.scrollTo(Self.top, anchor: .top)
            case .failed(let message): notice = BankNotice(.failure, message)
            case nil: break
            }
        }
    }
}
