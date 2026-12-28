import SwiftUI

/// Falha ao carregar, sempre com uma forma de tentar de novo.
public struct ErrorStateView: View {
    let message: String
    let retry: () async -> Void

    public init(message: String, retry: @escaping () async -> Void) {
        self.message = message
        self.retry = retry
    }

    public var body: some View {
        ContentUnavailableView {
            Label("Algo deu errado", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            // A ação do botão é síncrona, por isso a `Task`.
            Button("Tentar novamente") { Task { await retry() } }
                .buttonStyle(.borderedProminent)
        }
    }
}

#Preview {
    ErrorStateView(message: "Não foi possível carregar seus dados.") {}
}
