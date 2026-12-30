/// O que uma chamada tem de diferente. Os valores iniciais são os de uma leitura comum.
public struct FetchOptions: Sendable {
    /// `GET`, se nada for dito.
    public var method = HTTPMethod.get

    /// O que vai depois do `?`, como `["month": "2026-12"]`.
    ///
    /// O endereço de uma chamada fica nos logs do servidor. O que a pessoa digita, como o texto de uma busca, vai em ``body``.
    public var query: [String: String] = [:]

    /// O conteúdo do pedido, enviado como JSON.
    public var body: (any Encodable & Sendable)?

    /// Só o pareamento desliga: é ele que busca a chave.
    public var sendsDeviceKey = true
}

/// O que se pede ao servidor.
public enum HTTPMethod: String, Sendable {
    /// Ler.
    case get = "GET"
    /// Criar, ou buscar por um texto.
    case post = "POST"
    /// Mudar.
    case put = "PUT"
    /// Apagar. Repetir o pedido de algo que já saiu dá um ``FetchError/refused(status:message:)`` com o status 404.
    case delete = "DELETE"
}
