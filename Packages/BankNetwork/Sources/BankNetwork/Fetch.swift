import Foundation

/// Faz as chamadas ao Bank-BFF.
///
/// Uma instância conhece o endereço do servidor e sabe de onde tirar a chave do aparelho. Ela é chamada como uma função:
///
/// ```swift
/// let fetch = try Fetch(baseURL: server) { try await keychain.deviceKey() }
///
/// // Ler: o tipo pedido diz como a resposta é lida.
/// let statement: Statement = try await fetch("/v1/statement") { $0.query = ["month": "2026-12"] }
///
/// // Gravar: sem tipo pedido, a resposta é ignorada.
/// try await fetch("/v1/categories") {
///     $0.method = .post
///     $0.body = newCategory
/// }
/// ```
///
/// Toda falha chega como ``FetchError``, com uma mensagem que pode ir para a tela. A exceção é o cancelamento, que chega
/// como `CancellationError`: a tela saiu de cena e não há o que mostrar.
///
/// Nada fica guardado no aparelho. Veja ``liveTransport``.
public struct Fetch: Sendable {
    /// Quem leva a chamada até o servidor. Nos testes, uma closure que responde o que o teste quiser.
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    /// De onde vem a chave do aparelho. `nil` quando ele ainda não foi pareado.
    public typealias DeviceKey = @Sendable () async throws -> String?

    private let baseURL: URL
    private let deviceKey: DeviceKey
    private let transport: Transport

    /// - Parameters:
    ///   - baseURL: O endereço do servidor, em `https`. Em uma compilação de depuração, `http` é aceito para `localhost`.
    ///   - transport: Só os testes trocam.
    ///   - deviceKey: Chamada a cada pedido, para uma chave trocada ou apagada valer na hora. O erro dela é repassado como veio.
    /// - Throws: ``FetchError/unsafeAddress`` se a chave fosse viajar sem proteção.
    public init(
        baseURL: URL, transport: @escaping Transport = Fetch.liveTransport, deviceKey: @escaping DeviceKey
    ) throws(FetchError) {
        #if DEBUG
        let allowsLocalServer = true
        #else
        let allowsLocalServer = false
        #endif
        guard Self.isSafe(baseURL, allowsLocalServer: allowsLocalServer) else { throw .unsafeAddress }
        self.baseURL = baseURL
        self.transport = transport
        self.deviceKey = deviceKey
    }

    /// Faz a chamada e lê a resposta.
    ///
    /// - Parameters:
    ///   - path: O caminho da rota, como `/v1/home`. Um `?` aqui vira parte do caminho: o que vem depois dele vai em ``FetchOptions/query``.
    ///   - configure: O que esta chamada tem de diferente. Sem nada, é um `GET` com a chave do aparelho.
    /// - Throws: ``FetchError`` ou `CancellationError`.
    public func callAsFunction<Response: Decodable>(
        _ path: String, _ configure: (inout FetchOptions) -> Void = { _ in }
    ) async throws -> Response {
        let data = try await data(path, options(configure))
        do {
            return try JSONDecoder.bank.decode(Response.self, from: data)
        } catch {
            throw FetchError.invalidResponse(field: (error as? DecodingError)?.path)
        }
    }

    /// Faz a chamada e ignora o conteúdo da resposta. É a forma das mudanças, que o servidor responde sem conteúdo.
    ///
    /// Em ``FetchError/unreachable`` e ``FetchError/unavailable(message:)`` a mudança pode ter sido gravada sem a resposta chegar.
    /// Repita o mesmo pedido, com o mesmo `id`: o servidor não grava duas vezes.
    ///
    /// - Parameters:
    ///   - path: O caminho da rota, como `/v1/categories`.
    ///   - configure: O que esta chamada tem de diferente. Sem nada, é um `GET` com a chave do aparelho.
    /// - Throws: ``FetchError`` ou `CancellationError`.
    public func callAsFunction(
        _ path: String, _ configure: (inout FetchOptions) -> Void = { _ in }
    ) async throws {
        _ = try await data(path, options(configure))
    }

    private func options(_ configure: (inout FetchOptions) -> Void) -> FetchOptions {
        var options = FetchOptions()
        configure(&options)
        return options
    }

    private func data(_ path: String, _ options: FetchOptions) async throws -> Data {
        let request = try await request(path, options)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await transport(request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError {
            throw FetchError(error)
        }
        guard let response = response as? HTTPURLResponse else { throw FetchError.invalidResponse(field: nil) }
        if let error = FetchError(response, data) { throw error }
        return data
    }

    private func request(_ path: String, _ options: FetchOptions) async throws -> URLRequest {
        guard let url = url(path, query: options.query) else { throw FetchError.invalidRequest(status: nil) }
        var request = URLRequest(url: url)
        request.httpMethod = options.method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body = options.body {
            do {
                request.httpBody = try JSONEncoder().encode(body)
            } catch {
                throw FetchError.invalidRequest(status: nil)
            }
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if options.sendsDeviceKey {
            // Sem chave, o servidor só poderia recusar.
            guard let key = try await deviceKey() else { throw FetchError.notPaired(message: nil) }
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func url(_ path: String, query: [String: String]) -> URL? {
        guard path.hasPrefix("/"), var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else { return nil }
        let basePath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        components.path = basePath + path
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
            // O `URLComponents` deixa o `+` como está, e o servidor o leria como espaço.
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return components.url
    }

    static func isSafe(_ url: URL, allowsLocalServer: Bool) -> Bool {
        guard let host = url.host(), !host.isEmpty, url.user() == nil, url.query() == nil else { return false }
        switch url.scheme?.lowercased() {
        case "https": return true
        case "http": return allowsLocalServer && ["localhost", "127.0.0.1"].contains(host)
        default: return false
        }
    }
}
