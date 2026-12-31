import BankCore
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
            // A pessoa chega aqui sem ter pedido: precisa saber por quê.
            return state == .unpaired && service.wasRevoked ? .failed(ConnectionError.revoked.localizedDescription) : nil
        } catch {
            state = .unpaired
            return .failed(error.localizedDescription)
        }
    }

    func pair() async -> ConnectionResult? {
        guard code.count == PairingCode.length else {
            codeError = code.isEmpty ? "Digite o código." : "O código tem \(PairingCode.length) letras e números."
            return nil
        }
        return await perform {
            do {
                try await service.pair(code: code)
            } catch let error as ConnectionError {
                codeError = error.localizedDescription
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
            } catch let error as ConnectionError {
                // O servidor cancelou a chave: ela não serve mais para nada.
                try service.disconnect()
                state = .unpaired
                return .failed(error.localizedDescription)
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
