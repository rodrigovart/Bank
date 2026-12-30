import BankNetwork
import Foundation
import os

struct BFFConnectionService: ConnectionService {
    let client: BankClient
    let session: DeviceSession
    /// Como o aparelho aparece na lista do servidor.
    let deviceName: String

    func isPaired() throws -> Bool { try session.isPaired() }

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

    func disconnect() throws { try session.forget() }
}
