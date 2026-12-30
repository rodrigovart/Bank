import BankCore
import BankNetwork
import Foundation
import os

struct BFFConnectionService: ConnectionService {
    let client: BankClient
    let session: DeviceSession
    /// Como o aparelho aparece na lista do servidor.
    let deviceName: String

    func isPaired() throws -> Bool { try session.isPaired() }

    var wasRevoked: Bool { session.wasRevoked }

    func pair(code: String) async throws {
        // Antes da chamada: depois dela o código já foi gasto.
        try session.checkProtection()
        let pairing: BFF.Pairing
        do {
            pairing = try await client.pair(code: code, deviceName: deviceName)
        } catch FetchError.notPaired {
            throw ConnectionError.codeRefused
        }
        do {
            try session.pair(with: pairing.token)
        } catch {
            Logger(subsystem: "com.rodrigovart.Bank", category: "network").error("A chave não foi guardada: \(error)")
            throw ConnectionError.keyNotSaved
        }
    }

    func check() async throws {
        do {
            _ = try await client.banks()
        } catch FetchError.notPaired {
            throw ConnectionError.revoked
        }
    }

    func newCode() async throws -> PairingCode {
        try await session.confirmOwner()
        do {
            // Contado desde antes da chamada: o app nunca diz que vale um código que já venceu.
            let start = Date()
            let answer = try await client.newPairingCode()
            return PairingCode(code: answer.code, expiresAt: start.addingTimeInterval(TimeInterval(answer.expiresInSeconds)))
        } catch FetchError.notPaired {
            throw ConnectionError.revoked
        }
    }

    func disconnect() throws { try session.forget() }
}

extension DeviceSession {
    /// Em qualquer chamada, um 401 quer dizer que a chave enviada não vale mais. O app então volta para a tela de conectar.
    func revokingRefusedKeys(_ transport: @escaping Fetch.Transport) -> Fetch.Transport {
        { [self] request in
            let answer = try await transport(request)
            let prefix = "Bearer "
            // O pareamento vai sem chave: lá, o recusado é o código.
            if (answer.1 as? HTTPURLResponse)?.statusCode == 401,
               let header = request.value(forHTTPHeaderField: "Authorization"), header.hasPrefix(prefix) {
                do {
                    try revoke(String(header.dropFirst(prefix.count)))
                } catch {
                    Logger(subsystem: "com.rodrigovart.Bank", category: "network").error("A chave recusada não saiu do aparelho: \(error)")
                }
            }
            return answer
        }
    }
}
