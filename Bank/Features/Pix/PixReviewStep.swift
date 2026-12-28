import BankDesignSystem
import SwiftUI

struct PixReviewStep: View {
    @ObservedObject var viewModel: PixViewModel
    @State private var notice: Notice?

    var body: some View {
        PixStepLayout(
            buttonTitle: "Enviar Pix",
            isEnabled: !viewModel.isWorking,
            isWorking: viewModel.isWorking,
            notice: $notice,
            // `Task` solta de propósito: se a tela sumir, o envio não é interrompido entre o débito e o comprovante.
            action: { Task { await viewModel.confirmTransfer() } }
        ) {
            HighlightedValue(label: "Você vai enviar", value: CurrencyFormatter.string(from: viewModel.amount))

            if let recipient = viewModel.recipient {
                VStack(spacing: 12) {
                    DetailRow(label: "Para", value: recipient.name)
                    DetailRow(label: "Instituição", value: recipient.institution)
                    DetailRow(label: recipient.key.typeName, value: recipient.key.displayText)
                }
                .surfaceCard()
            }
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            notice = message.map { Notice(.failure, $0) }
        }
        .navigationTitle("Revisão")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.isWorking)
    }
}
