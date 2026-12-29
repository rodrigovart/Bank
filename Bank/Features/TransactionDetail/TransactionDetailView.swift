import BankDesignSystem
import SwiftUI

struct TransactionDetailView: View {
    @StateObject var viewModel: TransactionDetailViewModel
    /// A tela fecha quando dá certo: quem conta o resultado é a lista.
    let onSave: (BankNotice) -> Void

    @Environment(\.dismiss) private var dismiss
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
            }
            .padding(Spacing.medium)
        }
        .disabled(viewModel.isSaving)
        .bottomBar {
            Button("Salvar", action: save)
                .buttonStyle(.primary)
                .buttonLoading(viewModel.isSaving)
        }
    }

    private func header(_ transaction: Transaction) -> some View {
        VStack(spacing: Spacing.small) {
            BankIconBadge(transaction.icon)
            BankText(transaction.title, .heading)
                .multilineTextAlignment(.center)
            BankText(
                hidesAmounts ? HiddenAmount.text : transaction.formattedAmount,
                .amount,
                color: transaction.kind == .income ? .income : .primary
            )
            .accessibilityAmount(transaction.kind.rawValue, transaction.amount, isHidden: hidesAmounts)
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
            BankDetailRow(label: "Situação", value: transaction.isPending ? "Pendente" : "Confirmado")
        }
        .surfaceCard()
    }

    private func dateText(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: Locale(identifier: "pt_BR")).day().month(.wide).year())
    }

    private func save() {
        Task {
            switch await viewModel.save() {
            case .saved:
                onSave(BankNotice(.success, "Lançamento salvo"))
                dismiss()
            case .failed(let message): notice = BankNotice(.failure, message)
            case nil: break
            }
        }
    }
}

extension View {
    /// Abre o detalhe quando a pessoa toca em um `NavigationLink` com o `id` de um lançamento.
    func transactionDetails(onSave: @escaping (BankNotice) -> Void) -> some View {
        modifier(TransactionDestination(onSave: onSave))
    }
}

private struct TransactionDestination: ViewModifier {
    @EnvironmentObject private var container: AppContainer
    let onSave: (BankNotice) -> Void

    func body(content: Content) -> some View {
        content.navigationDestination(for: Transaction.ID.self) { id in
            TransactionDetailView(viewModel: container.makeTransactionDetailViewModel(id: id), onSave: onSave)
        }
    }
}
