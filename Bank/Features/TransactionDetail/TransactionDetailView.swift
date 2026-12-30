import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

struct TransactionDetailView: View {
    @StateObject var viewModel: TransactionDetailViewModel
    /// A tela fecha quando dá certo: quem conta o resultado é a lista.
    let onFinish: (BankNotice) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isAskingToDelete = false
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var notice: BankNotice?

    var body: some View {
        Group {
            if let detail = viewModel.detail {
                content(detail)
            } else if let error = viewModel.errorMessage {
                BankErrorState(message: error) { await viewModel.load() }
            } else {
                BankLoadingState()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
        .notice($notice)
        .navigationTitle("Lançamento")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
        .task { await viewModel.load() }
    }

    private func content(_ detail: TransactionDetail) -> some View {
        ScrollView {
            VStack(spacing: Spacing.medium) {
                header(detail.transaction)
                if viewModel.showsCategory { category(detail) }
                BankToggle(
                    detail.transaction.kind == .income ? "Contar como entrada" : "Contar como gasto",
                    note: countingNote(detail.transaction.purpose),
                    isOn: $viewModel.countsInTotals
                )
                .surfaceCard()
                facts(detail.transaction)
                if detail.transaction.isManual {
                    Button(role: .destructive) { isAskingToDelete = true } label: {
                        Label("Apagar lançamento", icon: .delete)
                    }
                    .buttonStyle(.text)
                }
            }
            .padding(Spacing.medium)
        }
        .disabled(viewModel.isWorking)
        .bottomBar {
            Button("Salvar") { run { await viewModel.save() } }
                .buttonStyle(.primary)
                .buttonLoading(viewModel.isWorking)
        }
        .bottomSheet(isPresented: $isAskingToDelete) { deletionSheet(detail.transaction) }
    }

    private func deletionSheet(_ transaction: Transaction) -> BankBottomSheet<some View> {
        BankBottomSheet(
            "Apagar lançamento",
            icon: .delete,
            message: "“\(transaction.title)” sai do Extrato e das somas do mês. Não dá para desfazer."
        ) {
            Button("Apagar", role: .destructive) {
                isAskingToDelete = false
                run { await viewModel.delete() }
            }
            .buttonStyle(.primary)
            Button("Cancelar") { isAskingToDelete = false }.buttonStyle(.secondary)
        }
    }

    private func header(_ transaction: Transaction) -> some View {
        VStack(spacing: Spacing.small) {
            BankIconBadge(transaction.icon)
            BankText(transaction.title, .heading)
                .multilineTextAlignment(.center)
            BankText(
                hidesAmounts ? BankHiddenAmount.text : transaction.formattedAmount,
                .amount,
                color: transaction.kind == .income ? .income : .primary,
                spokenText: hidesAmounts ? nil : transaction.spokenAmount
            )
        }
        .frame(maxWidth: .infinity)
    }

    private func category(_ detail: TransactionDetail) -> some View {
        BankCard("Categoria") {
            BankIconChipPicker(
                "Categoria",
                selection: $viewModel.categoryID,
                options: detail.categories.map { BankPickerOption($0.id, $0.name) }
            ) { id in
                (detail.categories.first { $0.id == id } ?? .other).icon
            }
            BankToggle(
                "Usar sempre neste lugar",
                note: "Os próximos com o nome “\(detail.transaction.title)” já entram nesta categoria.",
                isOn: $viewModel.appliesToPlace
            )
        }
    }

    private func countingNote(_ purpose: TransactionPurpose) -> String {
        switch purpose {
        case .regular: "Desligue para reembolso ou transferência."
        case .cardBill: "As compras do cartão já contaram no mês em que foram feitas."
        case .ownTransfer: "O dinheiro só mudou de conta."
        }
    }

    private func facts(_ transaction: Transaction) -> some View {
        VStack(spacing: Spacing.medium) {
            if let source = transaction.source { BankDetailRow(label: "Conta", value: source.name) }
            if let purpose = transaction.purpose.title { BankDetailRow(label: "Tipo", value: purpose) }
            BankDetailRow(label: "Data", value: dateText(transaction.date))
            if let installment = transaction.installment {
                BankDetailRow(label: "Parcela", value: "\(installment.number) de \(installment.total)")
            }
            BankDetailRow(label: "Situação", value: situation(of: transaction))
        }
        .surfaceCard()
    }

    private func situation(of transaction: Transaction) -> String {
        if transaction.isManual { return "Lançado à mão" }
        return transaction.isPending ? "Pendente" : "Confirmado"
    }

    private func dateText(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: Locale(identifier: "pt_BR")).day().month(.wide).year())
    }

    /// O toque do botão é síncrono, por isso a `Task`.
    private func run(_ action: @escaping () async -> TransactionEditResult?) {
        Task {
            switch await action() {
            case .saved: finish("Lançamento salvo")
            case .deleted: finish("Lançamento apagado")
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

extension View {
    /// Abre o detalhe quando a pessoa toca em um `NavigationLink` com o `id` de um lançamento.
    func transactionDetails(onFinish: @escaping (BankNotice) -> Void) -> some View {
        modifier(TransactionDestination(onFinish: onFinish))
    }
}

private struct TransactionDestination: ViewModifier {
    @EnvironmentObject private var container: AppContainer
    let onFinish: (BankNotice) -> Void

    func body(content: Content) -> some View {
        content.navigationDestination(for: Transaction.ID.self) { id in
            TransactionDetailView(viewModel: container.makeTransactionDetailViewModel(id: id), onFinish: onFinish)
        }
    }
}
