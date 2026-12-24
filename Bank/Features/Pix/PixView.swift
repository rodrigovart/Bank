import SwiftUI

struct PixView: View {
    @StateObject var viewModel: PixViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Enviar Pix") {
                    TextField("Chave Pix (CPF, e-mail, telefone ou aleatória)", text: $viewModel.key)
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                    TextField("Valor (R$)", text: $viewModel.amountText)
                        .keyboardType(.decimalPad)
                }

                if let error = viewModel.errorMessage {
                    Text(error).foregroundStyle(.red)
                }

                if let sent = viewModel.sentTransaction {
                    Section("Pix enviado") {
                        Text(sent.formattedAmount).font(.headline)
                        Text(sent.title).foregroundStyle(.secondary)
                    }
                }

                Button("Enviar Pix") {
                    Task { await viewModel.send() }
                }
                .disabled(!viewModel.canSend)
            }
            .navigationTitle("Pix")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }
}
