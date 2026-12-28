import BankDesignSystem
import SwiftUI

struct PixAmountStep: View {
    @ObservedObject var viewModel: PixViewModel

    var body: some View {
        PixStepLayout(
            buttonTitle: "Revisar",
            isEnabled: viewModel.canConfirmAmount,
            isWorking: viewModel.isWorking,
            action: viewModel.confirmAmount
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Qual é o valor?")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                if let recipient = viewModel.recipient {
                    Text("Para \(recipient.name)")
                        .foregroundStyle(Color.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: Spacing.small) {
                CurrencyField("Valor", amount: $viewModel.amount, textStyle: .largeTitle, focusesOnAppear: true)
                Text("Saldo disponível: \(CurrencyFormatter.string(from: viewModel.balance))")
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
            .surfaceCard()

            if let error = viewModel.errorMessage { InlineError(message: error) }
        }
        .navigationTitle("Valor")
        .navigationBarTitleDisplayMode(.inline)
    }
}
