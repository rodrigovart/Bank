import Foundation

/// Contrato para ligar e desligar este aparelho do servidor.
protocol ConnectionService: Sendable {
    /// Não pede para a pessoa se identificar.
    func isPaired() throws -> Bool
    /// Troca o código, que só vale uma vez, pela chave do aparelho.
    func pair(code: String) async throws
    /// Falha se o servidor não responde ou não aceita mais a chave.
    func check() async throws
    /// Apaga a chave deste aparelho.
    func disconnect() throws
}
