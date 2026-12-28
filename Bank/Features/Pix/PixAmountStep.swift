import BankDesignSystem
import SwiftUI

struct PixAmountStep: View {
    @ObservedObject var viewModel: PixViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false

    var body: some View {
        PixStepLayout(
            buttonTitle: "Revisar",
            isEnabled: viewModel.canConfirmAmount,
            isWorking: viewModel.isWorking,
            action: viewModel.confirmAmount
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Qual é o valor?").textRole(.title)
                if let recipient = viewModel.recipient {
                    Paragraph("Para \(recipient.name)")
                        .foregroundStyle(Color.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: Spacing.small) {
                CurrencyField("Valor", amount: $viewModel.amount, textStyle: .largeTitle, focusesOnAppear: true)
                Text("Saldo disponível: \(HiddenAmount.text(for: viewModel.balance, isHidden: hidesAmounts))")
                    .textRole(.detail)
                    .accessibilityAmount("Saldo disponível", viewModel.balance, isHidden: hidesAmounts)
            }
            .surfaceCard()

            if let error = viewModel.errorMessage { InlineError(message: error) }
        }
        .navigationTitle("Valor")
        .navigationBarTitleDisplayMode(.inline)
    }
}
