import BankNetwork
import Foundation
import os
@testable import Bank

/// Responde no lugar do Bank-BFF e guarda o que recebeu.
final class BFFServerStub: Sendable {
    private let status: Int
    private let data: Data
    private let received = OSAllocatedUnfairLock(initialState: [URLRequest]())

    init(status: Int = 204, data: Data = Data()) {
        self.status = status
        self.data = data
    }

    /// Uma resposta do Bank-BFF de verdade, gravada com os dados inventados do QA.
    convenience init(fixture: String) throws {
        guard let url = Bundle(for: BFFServerStub.self).url(forResource: fixture, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        self.init(status: 200, data: try Data(contentsOf: url))
    }

    var requests: [URLRequest] { received.withLock { $0 } }

    func client(deviceKey: @escaping Fetch.DeviceKey = { "chave-falsa" }) throws -> BankClient {
        guard let url = URL(string: "https://bff.exemplo") else { throw URLError(.badURL) }
        let fetch = try Fetch(baseURL: url, transport: { [self] request in
            received.withLock { $0.append(request) }
            guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
                throw URLError(.badServerResponse)
            }
            return (data, response)
        }, deviceKey: deviceKey)
        return BankClient(fetch: fetch)
    }
}
