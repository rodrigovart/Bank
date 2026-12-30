import BankNetwork
import Foundation
import os
@testable import Bank

/// Responde no lugar do Bank-BFF e guarda o que recebeu.
final class BFFServerStub: Sendable {
    private let answer: @Sendable (URLRequest) -> (status: Int, data: Data)
    private let received = OSAllocatedUnfairLock(initialState: [URLRequest]())

    init(status: Int = 204, data: Data = Data()) {
        answer = { _ in (status, data) }
    }

    /// Para quando a resposta muda conforme o pedido.
    init(answer: @escaping @Sendable (URLRequest) -> (status: Int, data: Data)) {
        self.answer = answer
    }

    /// Uma resposta do Bank-BFF de verdade, gravada com os dados inventados do QA.
    convenience init(fixture: String) throws {
        self.init(status: 200, data: try Self.fixture(fixture))
    }

    static func fixture(_ name: String) throws -> Data {
        guard let url = Bundle(for: BFFServerStub.self).url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }

    var requests: [URLRequest] { received.withLock { $0 } }

    func client(deviceKey: @escaping Fetch.DeviceKey = { "chave-falsa" }) throws -> BankClient {
        guard let url = URL(string: "https://bff.exemplo") else { throw URLError(.badURL) }
        return BankClient(fetch: try Fetch(baseURL: url, transport: transport, deviceKey: deviceKey))
    }

    var transport: Fetch.Transport {
        { [self] request in
            received.withLock { $0.append(request) }
            let (status, data) = answer(request)
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)
            else { throw URLError(.badServerResponse) }
            return (data, response)
        }
    }
}
