import Foundation

/// Contrato para ligar e desligar este aparelho do servidor.
public protocol ConnectionService: Sendable {
    /// Não pede para a pessoa se identificar.
    func isPaired() throws -> Bool
    /// O servidor cancelou a chave deste aparelho, e não foi a pessoa que desconectou.
    var wasRevoked: Bool { get }
    /// Troca o código, que só vale uma vez, pela chave do aparelho. Falha com `ConnectionError` se ele não serviu.
    func pair(code: String) async throws
    /// Falha com `ConnectionError.revoked` se o servidor não aceita mais a chave.
    func check() async throws
    /// Pede o Face ID, sempre, e devolve um código para conectar outro aparelho. O anterior deixa de valer.
    /// Falha com `ConnectionError.revoked` se o servidor não aceita mais a chave.
    func newCode() async throws -> PairingCode
    /// Apaga a chave deste aparelho.
    func disconnect() throws
}

/// O que outro aparelho digita para se conectar. Vale uma vez.
public struct PairingCode: Equatable, Sendable {
    /// Sem contar os traços.
    public static let length = 12

    public let code: String
    public let expiresAt: Date

    public init(code: String, expiresAt: Date) {
        self.code = code
        self.expiresAt = expiresAt
    }
}

public enum ConnectionError: LocalizedError, Equatable {
    case codeRefused
    /// O código foi gasto, e a chave que veio no lugar dele se perdeu.
    case keyNotSaved
    case revoked

    public var errorDescription: String? {
        switch self {
        case .codeRefused: "Código errado ou vencido. Gere outro."
        case .keyNotSaved: "O iPhone não conseguiu guardar a chave, e este código não vale mais. Gere outro."
        case .revoked: "Este iPhone foi desconectado no servidor. Gere outro código para conectar."
        }
    }
}
