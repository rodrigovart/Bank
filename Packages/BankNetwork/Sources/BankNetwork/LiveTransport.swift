import Foundation

extension Fetch {
    /// Leva as chamadas pela internet, sem deixar nada no aparelho.
    ///
    /// - Não guarda respostas, cookies nem senhas, em disco ou na memória.
    /// - Não segue redirecionamento: a chave iria para um endereço que ninguém conferiu.
    /// - Não espera a internet voltar: sem ela, a tela avisa na hora.
    /// - Desiste em 30 segundos. O servidor dorme quando ninguém usa, e a primeira chamada do dia o acorda.
    public static let liveTransport: Transport = { request in try await liveSession.data(for: request) }

    static let liveSession = URLSession(configuration: liveConfiguration, delegate: RedirectBlocker(), delegateQueue: nil)

    static var liveConfiguration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.waitsForConnectivity = false
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 30
        return configuration
    }
}

final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
