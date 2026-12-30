import Foundation

struct BFFConnectionService: ConnectionService {
    let client: BankClient
    let session: DeviceSession
    /// Como o aparelho aparece na lista do servidor.
    let deviceName: String

    func isPaired() throws -> Bool { try session.isPaired() }

    func pair(code: String) async throws {
        // Antes da chamada: depois dela o código já foi gasto.
        try session.checkProtection()
        let pairing = try await client.pair(code: code, deviceName: deviceName)
        try session.pair(with: pairing.token)
    }

    func check() async throws { _ = try await client.banks() }

    func disconnect() throws { try session.forget() }
}
