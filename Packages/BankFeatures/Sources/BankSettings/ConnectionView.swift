import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// Conecta este iPhone ao servidor. O app também a abre no lugar das abas, quando falta a chave.
public struct ConnectionView: View {
    @StateObject private var viewModel: ConnectionViewModel
    @State private var notice: BankNotice?
    @State private var isAskingToDisconnect = false

    public init(service: any ConnectionService) {
        _viewModel = StateObject(wrappedValue: ConnectionViewModel(service: service))
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                switch viewModel.state {
                case .loading: BankLoadingState()
                case .unpaired: pairing
                case .paired: connected
                }
            }
            .padding(Spacing.medium)
        }
        .scrollDismissesKeyboard(.interactively)
        .disabled(viewModel.isWorking)
        // Antes da barra: o aviso fica acima do botão, e não por cima dele.
        .notice($notice)
        .bottomBar { mainAction }
        .appBackground()
        .navigationTitle("Seus dados")
        .navigationBarTitleDisplayMode(.inline)
        .bottomSheet(isPresented: $isAskingToDisconnect) { disconnectionSheet }
        .task { show(await viewModel.load()) }
    }

    @ViewBuilder private var pairing: some View {
        BankScreenHeader(
            "Conectar este iPhone",
            message: "Gere um código no servidor e digite aqui. Ele vale por 10 minutos e só uma vez.",
            badge: .icon(.bank)
        )
        BankInputField("Código", text: $viewModel.code, error: viewModel.codeError)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .onSubmit { run { await viewModel.pair() } }
        BankIconNote("A chave fica só neste iPhone, protegida por Face ID ou pelo código dele.", icon: .locked)
    }

    @ViewBuilder private var connected: some View {
        BankScreenHeader(
            "iPhone conectado",
            message: "O Face ID ou o código do iPhone protege o acesso aos seus dados.",
            badge: .icon(.locked)
        )
        Button("Desconectar este iPhone", role: .destructive) { isAskingToDisconnect = true }
            .buttonStyle(.text)
    }

    @ViewBuilder private var mainAction: some View {
        switch viewModel.state {
        case .loading: EmptyView()
        case .unpaired: action("Conectar") { await viewModel.pair() }
        case .paired: action("Conferir conexão") { await viewModel.check() }
        }
    }

    private func action(_ title: String, _ work: @escaping () async -> ConnectionResult?) -> some View {
        Button(title) { run(work) }
            .buttonStyle(.primary)
            .buttonLoading(viewModel.isWorking)
    }

    private var disconnectionSheet: BankBottomSheet<some View> {
        BankBottomSheet(
            "Desconectar este iPhone", icon: .bank,
            message: "A chave sai deste iPhone. Para conectar de novo, você vai precisar de outro código."
        ) {
            Button("Desconectar", role: .destructive) {
                isAskingToDisconnect = false
                run { await viewModel.disconnect() }
            }
            .buttonStyle(.primary)
            Button("Cancelar") { isAskingToDisconnect = false }.buttonStyle(.secondary)
        }
    }

    /// O toque do botão é síncrono, por isso a `Task`.
    private func run(_ work: @escaping () async -> ConnectionResult?) {
        Task { show(await work()) }
    }

    private func show(_ result: ConnectionResult?) {
        switch result {
        case .paired: notice = BankNotice(.success, "iPhone conectado")
        case .working: notice = BankNotice(.success, "Conexão funcionando")
        case .disconnected: notice = BankNotice(.success, "iPhone desconectado")
        case .failed(let message): notice = BankNotice(.failure, message)
        case nil: break
        }
    }
}
