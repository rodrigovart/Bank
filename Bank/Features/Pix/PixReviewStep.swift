import SwiftUI

struct PixReviewStep: View {
    @ObservedObject var viewModel: PixViewModel

    var body: some View {
        PixStepLayout(
            buttonTitle: "Enviar Pix",
            isEnabled: !viewModel.isWorking,
            isWorking: viewModel.isWorking,
            action: { Task { await viewModel.confirmTransfer() } }
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Você vai enviar")
                    .foregroundStyle(Color(.textSecondary))
                Text(CurrencyFormatter.string(from: viewModel.amount))
                    .font(.largeTitle.bold())
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)

            if let recipient = viewModel.recipient {
                VStack(spacing: 12) {
                    PixDetailRow(label: "Para", value: recipient.name)
                    PixDetailRow(label: "Instituição", value: recipient.institution)
                    PixDetailRow(label: recipient.key.typeName, value: recipient.key.displayText)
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

struct PixDetailRow: View {
    let label: String
    let value: String

    var body: some View {
        LabeledContent {
            Text(value)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
        } label: {
            Text(label).foregroundStyle(Color(.textSecondary))
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
