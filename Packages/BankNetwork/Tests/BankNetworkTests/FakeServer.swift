import Foundation
@testable import BankNetwork

/// Responde sempre a mesma coisa e guarda o que recebeu.
final class FakeServer: Sendable {
    let url = URL(string: "https://bff.exemplo").unsafelyUnwrapped
    private let status: Int
    private let json: String
    private let headers: [String: String]
    private let received = Box<[URLRequest]>([])

    init(status: Int = 200, json: String = "", headers: [String: String] = [:]) {
        self.status = status
        self.json = json
        self.headers = headers
    }

    var requests: [URLRequest] { received.update { $0 } }

    var transport: Fetch.Transport {
        { [self] request in
            received.update { $0.append(request) }
            let response = request.url.flatMap {
                HTTPURLResponse(url: $0, statusCode: status, httpVersion: nil, headerFields: headers)
            }
            guard let response else { throw URLError(.badURL) }
            return (Data(json.utf8), response)
        }
    }

    func fetch(at address: String? = nil, key: String? = "chave-falsa") throws -> Fetch {
        try Fetch(baseURL: address.flatMap(URL.init) ?? url, transport: transport) { key }
    }
}

/// Um valor que várias tarefas podem ler e mudar.
final class Box<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) { self.value = value }

    func update<Result>(_ change: (inout Value) -> Result) -> Result {
        lock.withLock { change(&value) }
    }
}
