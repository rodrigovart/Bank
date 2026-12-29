import BankDesignSystem
import SwiftUI

struct PixAmountStep: View {
    @ObservedObject var viewModel: PixViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false

    var body: some View {
        BankStepLayout(
            buttonTitle: "Revisar",
            isEnabled: viewModel.canConfirmAmount,
            isWorking: viewModel.isWorking,
            action: viewModel.confirmAmount
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                BankText("Qual é o valor?", .title)
                if let recipient = viewModel.recipient {
                    BankParagraph("Para \(recipient.name)")
                        .foregroundStyle(Color.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: Spacing.small) {
                BankAmountField("Valor", amount: $viewModel.amount, size: .large, focusesOnAppear: true)
                BankText("Saldo disponível: \(HiddenAmount.text(for: viewModel.balance, isHidden: hidesAmounts))", .detail)
                    .accessibilityAmount("Saldo disponível", viewModel.balance, isHidden: hidesAmounts)
            }
            .surfaceCard()

            if let error = viewModel.errorMessage { BankInlineError(message: error) }
        }
        .navigationTitle("Valor")
        .navigationBarTitleDisplayMode(.inline)
    }
}
