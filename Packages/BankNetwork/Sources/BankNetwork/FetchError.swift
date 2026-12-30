import Foundation

/// Por que uma chamada falhou. `localizedDescription` traz uma frase que pode ir para a tela.
///
/// Nenhum caso guarda a chave do aparelho nem o conteúdo da resposta: dá para registrar o erro em um log.
public enum FetchError: Error, Equatable, Sendable {
    /// O iPhone está sem internet.
    case offline

    /// O servidor não respondeu a tempo, ou a conexão caiu no meio. Uma mudança pode ter sido gravada.
    case unreachable

    /// O servidor respondeu que não consegue atender agora. Uma mudança pode ter sido gravada.
    case unavailable(message: String?)

    /// O aparelho não tem chave, ou o servidor não a aceita mais. No pareamento, é o código que está errado ou vencido.
    case notPaired(message: String?)

    /// O servidor entendeu o pedido e não o aceitou. A mensagem dele foi escrita para quem usa o app.
    ///
    /// - `404`: não existe mais.
    /// - `409`: não combina com o que já existe, como um nome repetido.
    /// - `422`: o valor não serve.
    case refused(status: Int, message: String)

    /// Muitas chamadas seguidas. `retryAfter` diz quantos segundos esperar.
    case tooManyCalls(retryAfter: Int?)

    /// O pedido saiu errado do app: um defeito nosso, ou um app mais antigo que o servidor.
    /// `status` é `nil` quando ele nem chegou a sair.
    case invalidRequest(status: Int?)

    /// A resposta não é a que o app conhece. `field` diz onde, como `days.0.transactions.2.source`, e nunca o valor.
    case invalidResponse(field: String?)

    /// O endereço do servidor não é `https`.
    case unsafeAddress
}

extension FetchError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .offline: "Você está sem internet. Conecte-se e tente de novo."
        case .unreachable: "O servidor demorou para responder. Tente de novo."
        case .unavailable(let message): message ?? "O serviço está fora do ar. Tente de novo daqui a pouco."
        case .notPaired(let message): message ?? "Este iPhone não está conectado aos seus dados."
        case .refused(_, let message): message
        case .tooManyCalls: "Muitas tentativas seguidas. Espere um pouco e tente de novo."
        case .invalidRequest, .invalidResponse: "Algo deu errado. Veja se há uma versão nova do app."
        case .unsafeAddress: "O endereço do servidor não é seguro."
        }
    }
}

extension FetchError {
    init(_ error: URLError) {
        switch error.code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff, .callIsActive: self = .offline
        default: self = .unreachable
        }
    }

    /// `nil` quando a chamada deu certo.
    init?(_ response: HTTPURLResponse, _ data: Data) {
        let status = response.statusCode
        let body = try? JSONDecoder().decode(ErrorBody.self, from: data)
        switch status {
        case 200..<300:
            return nil
        case 401:
            self = .notPaired(message: body?.error)
        case 404, 409, 422:
            // Uma rota que não existe também é 404, mas quem responde é o framework, em inglês e com `statusCode`.
            guard let body, body.statusCode == nil else { fallthrough }
            self = .refused(status: status, message: body.error)
        case 400..<500 where status != 429:
            self = .invalidRequest(status: status)
        case 429:
            self = .tooManyCalls(retryAfter: response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init))
        case 500...:
            self = .unavailable(message: status == 503 ? body?.error : nil)
        default:
            // Um redirecionamento, que não é seguido.
            self = .invalidResponse(field: nil)
        }
    }

    private struct ErrorBody: Decodable {
        let error: String
        let statusCode: Int?
    }
}
