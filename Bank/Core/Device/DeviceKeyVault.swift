import Foundation

/// Guarda a chave que abre os dados da pessoa no servidor.
protocol DeviceKeyVault: Sendable {
    /// Recusa se o aparelho não consegue proteger a chave. Conferido antes de gastar o código, que só vale uma vez.
    func checkProtection() throws
    /// Não pede para a pessoa se identificar.
    func hasKey() throws -> Bool
    /// Pede para a pessoa se identificar. `nil` quando não há chave.
    func read() async throws -> String?
    func save(_ key: String) throws
    func delete() throws
}

enum DeviceKeyError: LocalizedError, Equatable {
    case noPasscode
    case cancelled
    case notConfirmed
    /// O código é o do sistema, para o log. Não diz nada da chave.
    case keychain(OSStatus)

    var errorDescription: String? {
        switch self {
        case .noPasscode: "Ative o código do iPhone em Ajustes. É ele, com o Face ID, que protege seus dados."
        case .cancelled: "Confirme que é você para ver seus dados."
        case .notConfirmed: "Não conseguimos confirmar que é você. Tente de novo."
        case .keychain: "Não foi possível usar a chave deste iPhone. Tente de novo."
        }
    }
}
