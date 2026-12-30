import BankCore
import BankDesignSystem
import SwiftUI

struct BillEditorView: View {
    @StateObject var viewModel: BillEditorViewModel
    /// A tela fecha quando dá certo: quem conta o resultado é a lista.
    let onFinish: (BankNotice) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isAskingToDelete = false
    @State private var notice: BankNotice?

    var body: some View {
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
        .navigationTitle(viewModel.isNew ? "Nova conta fixa" : "Editar conta fixa")
        .navigationBarTitleDisplayMode(.inline)
        .bottomSheet(isPresented: $isAskingToDelete) { deletionSheet }
        .task { await viewModel.load() }
    }

    private func form(_ options: NewTransactionOptions) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Spacing.large) {
                    BankInputField("Nome", text: $viewModel.name, error: viewModel.nameError)
                        .submitLabel(.done)
                        .id(Self.top)
                    BankCard("Valor") {
                        BankAmountField("Valor", amount: $viewModel.amount)
                        if let error = viewModel.amountError { BankInlineError(message: error) }
                        BankDivider()
                        BankToggle(
                            "O valor muda todo mês",
                            note: "Como luz e água: o app usa o último valor como previsão",
                            isOn: $viewModel.amountVaries
                        )
                    }
                    BankCard("Vence no dia") { BankDayPicker("Dia do vencimento", selection: dueDay) }
                    BankCard("De onde sai") {
                        BankIconChipPicker(
                            "De onde sai",
                            selection: $viewModel.sourceID,
                            options: options.sources.map { BankPickerOption($0.id, $0.name) }
                        ) { id in
                            (options.sources.first { $0.id == id } ?? .cash).icon
                        }
                    }
                    BankCard("Categoria") {
                        BankIconChipPicker(
                            "Categoria",
                            selection: $viewModel.categoryID,
                            options: options.categories.map { BankPickerOption($0.id, $0.name) }
                        ) { id in
                            (options.categories.first { $0.id == id } ?? .other).icon
                        }
                    }
                    if !viewModel.isNew {
                        Button(role: .destructive) { isAskingToDelete = true } label: {
                            Label("Apagar conta fixa", icon: .delete)
                        }
                        .buttonStyle(.text)
                    }
                }
                .padding(Spacing.medium)
            }
            .scrollDismissesKeyboard(.interactively)
            .disabled(viewModel.isWorking)
            .bottomBar {
                Button("Salvar") { run(showingErrorsWith: proxy) { await viewModel.save() } }
                    .buttonStyle(.primary)
                    .buttonLoading(viewModel.isWorking)
            }
        }
    }

    private static let top = "topo"

    /// O calendário aceita nenhum dia escolhido, e uma conta fixa sempre tem um.
    private var dueDay: Binding<Int?> {
        Binding(get: { viewModel.dueDay }, set: { if let day = $0 { viewModel.dueDay = day } })
    }

    private var deletionSheet: BankBottomSheet<some View> {
        BankBottomSheet(
            "Apagar conta fixa",
            icon: .delete,
            message: "O app deixa de esperar este pagamento. O que já está no Extrato continua lá."
        ) {
            Button("Apagar", role: .destructive) {
                isAskingToDelete = false
                run { await viewModel.delete() }
            }
            .buttonStyle(.primary)
            Button("Cancelar") { isAskingToDelete = false }.buttonStyle(.secondary)
        }
    }

    /// O toque do botão é síncrono, por isso a `Task`.
    private func run(showingErrorsWith proxy: ScrollViewProxy? = nil, _ action: @escaping () async -> BillEditResult?) {
        Task {
            switch await action() {
            case .saved: finish("Conta fixa salva")
            case .deleted: finish("Conta fixa apagada")
            // Os campos ficam no começo, e o botão se alcança do fim.
            case .invalid: proxy?.scrollTo(Self.top, anchor: .top)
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
        BillEditorView(viewModel: AppContainer().makeBillEditorViewModel(bill: SampleData().bills[0])) { _ in }
    }
}
