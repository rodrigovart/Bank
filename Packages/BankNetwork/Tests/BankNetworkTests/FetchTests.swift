import Foundation
import XCTest
@testable import BankNetwork

final class FetchTests: XCTestCase {
    func testReadsWithTheDeviceKey() async throws {
        let server = FakeServer(json: #"{"month": "2026-12"}"#)
        let fetch = try server.fetch()
        let home: Home = try await fetch("/v1/home")
        XCTAssertEqual(home, Home(month: "2026-12"))
        let request = try XCTUnwrap(server.requests.first)
        XCTAssertEqual(request.url?.absoluteString, "https://bff.exemplo/v1/home")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer chave-falsa")
        XCTAssertNil(request.httpBody)
        XCTAssertNil(request.value(forHTTPHeaderField: "Content-Type"))
    }

    func testSendsAChangeAndIgnoresTheEmptyAnswer() async throws {
        let server = FakeServer(status: 204)
        let fetch = try server.fetch()
        try await fetch("/v1/categories") {
            $0.method = .post
            $0.body = ["name": "Pão & café"]
        }
        let request = try XCTUnwrap(server.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try JSONDecoder().decode([String: String].self, from: XCTUnwrap(request.httpBody))
        XCTAssertEqual(body, ["name": "Pão & café"])
    }

    func testTheAddressKeepsWhatWasAsked() async throws {
        let server = FakeServer(status: 204)
        let fetch = try server.fetch(at: "https://bff.exemplo/base/")
        try await fetch("/v1/a?b#c") { $0.query = ["z": "1+1 & 2", "a": "ç"] }
        XCTAssertEqual(server.requests.first?.url?.absoluteString, "https://bff.exemplo/base/v1/a%3Fb%23c?a=%C3%A7&z=1%2B1%20%26%202")
    }

    func testAPathWithoutTheBarNeverLeaves() async throws {
        let server = FakeServer(status: 204)
        let fetch = try server.fetch()
        await assertFails(.invalidRequest(status: nil)) { try await fetch(".outro.exemplo/v1/home") }
        XCTAssertTrue(server.requests.isEmpty)
    }

    func testABodyThatCannotBeWrittenNeverLeaves() async throws {
        struct Broken: Encodable {
            func encode(to encoder: any Encoder) throws {
                throw EncodingError.invalidValue("saldo secreto", .init(codingPath: [], debugDescription: ""))
            }
        }
        let server = FakeServer(status: 204)
        let fetch = try server.fetch()
        await assertFails(.invalidRequest(status: nil)) {
            try await fetch("/v1/categories") {
                $0.method = .post
                $0.body = Broken()
            }
        }
        XCTAssertTrue(server.requests.isEmpty)
    }

    func testWithoutAKeyOnlyPairingGoesOut() async throws {
        let server = FakeServer(json: #"{"month": "2026-12"}"#)
        let fetch = try server.fetch(key: nil)
        await assertFails(.notPaired(message: nil)) { try await fetch("/v1/home") }
        XCTAssertTrue(server.requests.isEmpty)

        try await fetch("/v1/devices") {
            $0.method = .post
            $0.sendsDeviceKey = false
        }
        XCTAssertEqual(server.requests.count, 1)
        XCTAssertNil(server.requests.first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testTheKeyIsAskedOnEveryCallAndItsErrorIsNotHidden() async throws {
        struct FaceIDFailed: Error {}
        let keys = Box(["primeira", "segunda"])
        let server = FakeServer(status: 204)
        let fetch = try Fetch(baseURL: server.url, transport: server.transport) {
            guard let key = keys.update({ $0.isEmpty ? nil : $0.removeFirst() }) else { throw FaceIDFailed() }
            return key
        }
        try await fetch("/v1/home")
        try await fetch("/v1/home")
        XCTAssertEqual(
            server.requests.map { $0.value(forHTTPHeaderField: "Authorization") }, ["Bearer primeira", "Bearer segunda"]
        )
        do {
            try await fetch("/v1/home")
            XCTFail("A chave não pôde ser lida")
        } catch {
            XCTAssertTrue(error is FaceIDFailed)
        }
    }

    func testRefusalsBringTheServerMessage() async throws {
        let json = #"{"error": "Já existe uma categoria com esse nome."}"#
        for status in [404, 409, 422] {
            let fetch = try FakeServer(status: status, json: json).fetch()
            let error = FetchError.refused(status: status, message: "Já existe uma categoria com esse nome.")
            await assertFails(error) { try await fetch("/v1/categories") }
            XCTAssertEqual(error.localizedDescription, "Já existe uma categoria com esse nome.")
        }
    }

    func testEachStatusBecomesItsError() async throws {
        let message = #"{"error": "Frase."}"#
        let framework = #"{"message": "Route GET:/x not found", "error": "Not Found", "statusCode": 404}"#
        let cases: [(Int, String, FetchError)] = [
            (301, "", .invalidResponse(field: nil)),
            (400, message, .invalidRequest(status: 400)),
            (401, message, .notPaired(message: "Frase.")),
            (401, "", .notPaired(message: nil)),
            (404, framework, .invalidRequest(status: 404)),
            (409, "<html>", .invalidRequest(status: 409)),
            (413, message, .invalidRequest(status: 413)),
            (429, message, .tooManyCalls(retryAfter: 42)),
            (500, message, .unavailable(message: nil)),
            (502, "<html>", .unavailable(message: nil)),
            (503, message, .unavailable(message: "Frase.")),
        ]
        for (status, json, error) in cases {
            let fetch = try FakeServer(status: status, json: json, headers: ["retry-after": "42"]).fetch()
            await assertFails(error) { try await fetch("/v1/home") }
        }
    }

    func testConnectionFailures() async throws {
        let cases: [(URLError.Code, FetchError)] = [
            (.notConnectedToInternet, .offline), (.timedOut, .unreachable), (.networkConnectionLost, .unreachable),
            (.cannotFindHost, .unreachable), (.secureConnectionFailed, .unreachable),
        ]
        for (code, error) in cases {
            let fetch = try Fetch(baseURL: FakeServer().url, transport: { _ in throw URLError(code) }, deviceKey: { "x" })
            await assertFails(error) { try await fetch("/v1/home") }
        }
    }

    func testCancellingIsNotAFailureToShow() async throws {
        let fetch = try Fetch(baseURL: FakeServer().url, transport: { _ in throw URLError(.cancelled) }, deviceKey: { "x" })
        do {
            try await fetch("/v1/home")
            XCTFail("Foi cancelada")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    func testAnUnexpectedAnswerSaysWhereAndNeverTheValue() async throws {
        struct Day: Decodable { let items: [Item] }
        struct Item: Decodable { let cents: Int }
        let cases: [(String, String?)] = [
            (#"{"items": [{"cents": 1}, {"cents": "saldo secreto"}]}"#, "items.1.cents"),
            (#"{"items": [{}]}"#, "items.0.cents"),
            ("", nil),
        ]
        for (json, field) in cases {
            let fetch = try FakeServer(json: json).fetch()
            await assertFails(.invalidResponse(field: field)) { let _: Day = try await fetch("/v1/home") }
        }

        // Dinheiro vem em centavos inteiros. Aqui o sistema recusa sem dizer o campo.
        let fetch = try FakeServer(json: #"{"items": [{"cents": 10.55}]}"#).fetch()
        do {
            let _: Day = try await fetch("/v1/home")
            XCTFail("Centavo não tem fração")
        } catch FetchError.invalidResponse {}
    }

    func testReadsAnInstantWithOrWithoutFraction() async throws {
        let fetch = try FakeServer(json: #"["2026-12-29T09:00:00.500Z", "2026-12-29T09:00:00Z"]"#).fetch()
        let dates: [Date] = try await fetch("/v1/home")
        XCTAssertEqual(dates[0].timeIntervalSince(dates[1]), 0.5, accuracy: 0.001)
        let wrong = try FakeServer(json: #"["2026-12-29"]"#).fetch()
        await assertFails(.invalidResponse(field: "0")) { let _: [Date] = try await wrong("/v1/home") }
    }

    func testOnlyASafeAddressReceivesTheKey() throws {
        func isSafe(_ text: String, local: Bool = false) throws -> Bool {
            Fetch.isSafe(try XCTUnwrap(URL(string: text)), allowsLocalServer: local)
        }
        XCTAssertTrue(try isSafe("https://bff.exemplo"))
        for address in ["http://bff.exemplo", "http://localhost:3000", "ftp://bff.exemplo", "bff.exemplo", "https://a:b@bff.exemplo"] {
            XCTAssertFalse(try isSafe(address), address)
        }
        XCTAssertTrue(try isSafe("http://localhost:3000", local: true))
        XCTAssertFalse(try isSafe("http://localhost.exemplo", local: true))
        XCTAssertThrowsError(try FakeServer().fetch(at: "http://bff.exemplo")) {
            XCTAssertEqual($0 as? FetchError, .unsafeAddress)
        }
    }

    func testTheLiveTransportKeepsNothingAndFollowsNoRedirect() async throws {
        let configuration = Fetch.liveSession.configuration
        XCTAssertNil(configuration.urlCache)
        XCTAssertNil(configuration.httpCookieStorage)
        XCTAssertNil(configuration.urlCredentialStorage)
        XCTAssertFalse(configuration.waitsForConnectivity)

        let url = FakeServer().url
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: nil))
        let blocker = try XCTUnwrap(Fetch.liveSession.delegate as? RedirectBlocker)
        let next = await blocker.urlSession(
            Fetch.liveSession, task: Fetch.liveSession.dataTask(with: url), willPerformHTTPRedirection: response,
            newRequest: URLRequest(url: url)
        )
        XCTAssertNil(next)
    }

    private func assertFails(
        _ expected: FetchError, file: StaticString = #filePath, line: UInt = #line, _ call: () async throws -> Void
    ) async {
        do {
            try await call()
            XCTFail("Deveria falhar com \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? FetchError, expected, file: file, line: line)
        }
    }
}

private struct Home: Decodable, Equatable { let month: String }
