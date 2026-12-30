import BankNetwork
import Foundation

enum ConnectionResult: Equatable {
    case paired, working, disconnected, failed(String)
}

/// Liga este iPhone aos dados que estão no servidor.
@MainActor
final class ConnectionViewModel: ObservableObject {
    enum State: Equatable {
        case loading, unpaired, paired
    }

    @Published var code = "" { didSet { codeError = nil } }
    @Published private(set) var codeError: String?
    @Published private(set) var state = State.loading
    @Published private(set) var isWorking = false

    private let service: any ConnectionService

    init(service: any ConnectionService) {
        self.service = service
    }

    func load() async -> ConnectionResult? {
        do {
            state = try service.isPaired() ? .paired : .unpaired
            return nil
        } catch {
            state = .unpaired
            return .failed(error.localizedDescription)
        }
    }

    func pair() async -> ConnectionResult? {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            codeError = "Digite o código."
            return nil
        }
        return await perform {
            do {
                try await service.pair(code: code)
            } catch FetchError.notPaired(let message) {
                codeError = message ?? "Código errado ou vencido. Gere outro."
                return nil
            }
            self.code = ""
            state = .paired
            return .paired
        }
    }

    /// Pede o Face ID, se a chave ainda não foi liberada, e faz uma leitura de verdade.
    func check() async -> ConnectionResult? {
        await perform {
            do {
                try await service.check()
                return .working
            } catch FetchError.notPaired {
                // O servidor cancelou a chave: ela não serve mais para nada.
                try service.disconnect()
                state = .unpaired
                return .failed("Este iPhone foi desconectado no servidor. Gere outro código para conectar.")
            }
        }
    }

    func disconnect() async -> ConnectionResult? {
        await perform {
            try service.disconnect()
            state = .unpaired
            return .disconnected
        }
    }

    /// Uma ação por vez: um toque duplo gastaria o código, que só vale uma vez.
    private func perform(_ action: () async throws -> ConnectionResult?) async -> ConnectionResult? {
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        do {
            return try await action()
        } catch is CancellationError {
            return nil
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
