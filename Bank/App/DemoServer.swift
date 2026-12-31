#if DEBUG
import BankNetwork
import Foundation
import os

/// Responde no lugar do Bank-BFF nos testes de interface. Não existe na versão publicada.
enum DemoServer {
    /// Qualquer outro é recusado, como um código vencido.
    static let code = "ABCDEFGHJKMN"

    static let transport: Fetch.Transport = { request in
        let (status, json) = answer(to: request)
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)
        else { throw URLError(.badURL) }
        return (Data(json.utf8), response)
    }

    private static func answer(to request: URLRequest) -> (Int, String) {
        switch request.url?.path() {
        case "/v1/devices":
            let body = request.httpBody.flatMap { try? JSONDecoder().decode([String: String].self, from: $0) }
            let typed = body?["code"]?.replacingOccurrences(of: "-", with: "").uppercased()
            return typed == code ? (201, #"{"token": "demonstracao"}"#) : (401, #"{"error": "Código errado ou vencido. Gere outro."}"#)
        case "/v1/devices/codes": return (201, #"{"code": "ABCD-EFGH-JKMN", "expiresInSeconds": 600}"#)
        case "/v1/banks": return (200, #"{"accountsTotalCents": 0, "banks": [], "missing": []}"#)
        default: return (503, #"{"error": "Não foi possível carregar seus dados agora."}"#)
        }
    }
}

/// O Keychain guardaria a chave de um teste para o outro.
final class MemoryVault: DeviceKeyVault {
    private let key = OSAllocatedUnfairLock<String?>(initialState: nil)

    func checkProtection() throws {}
    func hasKey() throws -> Bool { key.withLock { $0 != nil } }
    func read() async throws -> String? { key.withLock { $0 } }
    func readWithBiometrics() async throws -> String? { try await read() }
    func save(_ new: String) throws { key.withLock { $0 = new } }
    func delete() throws { key.withLock { $0 = nil } }
}
#endif
