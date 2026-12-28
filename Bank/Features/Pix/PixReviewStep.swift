import BankDesignSystem
import SwiftUI

struct PixReviewStep: View {
    @ObservedObject var viewModel: PixViewModel

    var body: some View {
        PixStepLayout(
            buttonTitle: "Enviar Pix",
            isEnabled: !viewModel.isWorking,
            isWorking: viewModel.isWorking,
            // `Task` solta de propósito: se a tela sumir, o envio não é interrompido entre o débito e o comprovante.
            action: { Task { await viewModel.confirmTransfer() } }
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Você vai enviar")
                    .foregroundStyle(Color.textSecondary)
                Text(CurrencyFormatter.string(from: viewModel.amount))
                    .font(.largeTitle.bold())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)

            if let recipient = viewModel.recipient {
                VStack(spacing: 12) {
                    DetailRow(label: "Para", value: recipient.name)
                    DetailRow(label: "Instituição", value: recipient.institution)
                    DetailRow(label: recipient.key.typeName, value: recipient.key.displayText)
                }
                .surfaceCard()
            }

            if let error = viewModel.errorMessage { InlineError(message: error) }
        }
        .navigationTitle("Revisão")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.isWorking)
    }
}
