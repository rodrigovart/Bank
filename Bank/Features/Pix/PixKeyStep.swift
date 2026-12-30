import BankDesignSystem
import SwiftUI

struct PixKeyStep: View {
    @ObservedObject var viewModel: PixViewModel
    @FocusState private var isFocused: Bool

    var body: some View {
        BankStepLayout(
            buttonTitle: "Continuar",
            isEnabled: viewModel.canConfirmKey,
            isWorking: viewModel.isWorking,
            action: submit
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                BankText("Para quem você quer transferir?", .title)
                BankParagraph("Digite um CPF, celular, e-mail ou chave aleatória.")
                    .foregroundStyle(Color.textSecondary)
            }

            BankInputField("Chave Pix", text: $viewModel.keyText, error: viewModel.errorMessage)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)
                .submitLabel(.continue)
                .focused($isFocused)
                .onSubmit { if viewModel.canConfirmKey { submit() } }
        }
        .navigationTitle("Pix")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isFocused = true }
    }

    private func submit() {
        // A ação do botão é síncrona, por isso a `Task`.
        Task { await viewModel.confirmKey() }
    }
}
