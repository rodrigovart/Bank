import BankDesignSystem
import SwiftUI

struct PixKeyStep: View {
    @ObservedObject var viewModel: PixViewModel
    @FocusState private var isFocused: Bool

    var body: some View {
        PixStepLayout(
            buttonTitle: "Continuar",
            isEnabled: viewModel.canConfirmKey,
            isWorking: viewModel.isWorking,
            action: submit
        ) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text("Para quem você quer transferir?")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Digite um CPF, celular, e-mail ou chave aleatória.")
                    .foregroundStyle(Color.textSecondary)
            }

            TextField("Chave Pix", text: $viewModel.keyText)
                .font(.title3)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.emailAddress)
                .submitLabel(.continue)
                .focused($isFocused)
                .onSubmit { if viewModel.canConfirmKey { submit() } }
                .surfaceCard()

            if let error = viewModel.errorMessage { InlineError(message: error) }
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
