import BankCore
import BankDesignSystem
import SwiftUI

/// Mostra um código para conectar outro aparelho, depois do Face ID.
struct PairingCodeView: View {
    @StateObject private var viewModel: PairingCodeViewModel
    @State private var notice: BankNotice?
    @Environment(\.scenePhase) private var scenePhase

    init(service: any ConnectionService) {
        _viewModel = StateObject(wrappedValue: PairingCodeViewModel(service: service))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                if let code = viewModel.code { ready(code) } else { locked }
            }
            .padding(Spacing.medium)
        }
        .notice($notice)
        .bottomBar { action }
        .appBackground()
        .navigationTitle("Conectar outro aparelho")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { viewModel.forget() }
        // O Face ID deixa o app inativo, e não em segundo plano.
        .onChange(of: scenePhase) { _, phase in if phase == .background { viewModel.forget() } }
    }

    private var locked: some View {
        BankScreenHeader(
            "Confirme que é você",
            message: "Quem tiver o código vê os seus dados. Por isso o app pede o Face ID toda vez, mesmo se você acabou de abrir.",
            badge: .icon(.locked)
        )
    }

    @ViewBuilder private func ready(_ code: PairingCode) -> some View {
        BankScreenHeader(
            "Digite no outro aparelho",
            message: "Abra o Bank nele e digite este código na tela Conectar este iPhone.",
            badge: .icon(.phone)
        )
        TimelineView(.periodic(from: .now, by: 1)) { context in
            BankCodeCard(code.code, note: code.validityText(at: context.date))
        }
        BankIconNote("O código some quando você sai desta tela. Gerar outro cancela este.", icon: .locked)
    }

    @ViewBuilder private var action: some View {
        if viewModel.code == nil {
            generateButton("Gerar código com Face ID").buttonStyle(.primary).buttonLoading(viewModel.isWorking)
        } else {
            generateButton("Gerar outro código").buttonStyle(.secondary).buttonLoading(viewModel.isWorking)
        }
    }

    private func generateButton(_ title: String) -> some View {
        // O toque do botão é síncrono, por isso a `Task`.
        Button(title) {
            Task { if let error = await viewModel.generate() { notice = BankNotice(.failure, error) } }
        }
    }
}
