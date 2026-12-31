import BankCore
import BankNetwork
import BankTestSupport
import XCTest
@testable import Bank
@testable import BankSettings

@MainActor
final class DeviceSessionTests: XCTestCase {
    func testThePersonIsAskedOnceUntilTheAppLeavesTheScreen() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let session = DeviceSession(vault: vault)
        for _ in 1...3 {
            let key = try await session.deviceKey()
            XCTAssertEqual(key, "chave")
        }
        XCTAssertEqual(vault.reads, 1)
        session.lock()
        _ = try await session.deviceKey()
        XCTAssertEqual(vault.reads, 2)
    }

    func testScreensAskingAtOnceShareOnePrompt() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let session = DeviceSession(vault: vault)
        let gate = vault.holdReading()
        async let first = session.deviceKey()
        async let second = session.deviceKey()
        try await waitUntil { vault.reads > 0 }
        gate.finish()
        let keys = try await [first, second]
        XCTAssertEqual(keys, ["chave", "chave"])
        XCTAssertEqual(vault.reads, 1)
    }

    /// O app saiu da tela com o Face ID aberto: a resposta que chega depois não pode deixar a chave na memória.
    func testAReadThatEndsAfterTheLockDoesNotKeepTheKey() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let session = DeviceSession(vault: vault)
        let gate = vault.holdReading()
        async let late = session.deviceKey()
        try await waitUntil { vault.reads == 1 }
        session.lock()
        gate.finish()
        _ = try await late
        _ = try await session.deviceKey()
        XCTAssertEqual(vault.reads, 2)
    }

    func testARefusedFaceIDCanBeTriedAgain() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let session = DeviceSession(vault: vault)
        vault.failReading(with: .cancelled)
        do {
            _ = try await session.deviceKey()
            XCTFail("A pessoa cancelou")
        } catch {
            XCTAssertEqual(error as? DeviceKeyError, .cancelled)
        }
        vault.failReading(with: nil)
        let key = try await session.deviceKey()
        XCTAssertEqual(key, "chave")
    }

    func testPairingAndForgetting() async throws {
        let vault = DeviceKeyVaultStub()
        let session = DeviceSession(vault: vault)
        XCTAssertFalse(try session.isPaired())
        try session.pair(with: "nova")
        XCTAssertEqual(vault.key, "nova")
        let key = try await session.deviceKey()
        XCTAssertEqual(key, "nova")
        XCTAssertEqual(vault.reads, 0, "Quem acabou de parear não precisa se identificar")
        try session.forget()
        XCTAssertNil(vault.key)
        let none = try await session.deviceKey()
        XCTAssertNil(none)
    }

    // MARK: - Chave recusada

    private func ask(_ session: DeviceSession, status: Int) async throws {
        let server = BFFServerStub(status: status)
        guard let url = URL(string: "https://bff.exemplo") else { throw URLError(.badURL) }
        let fetch = try Fetch(baseURL: url, transport: session.revokingRefusedKeys(server.transport)) {
            try await session.deviceKey()
        }
        try await fetch("/v1/home")
    }

    func testAnyScreenLearnsThatTheKeyWasCancelled() async throws {
        let vault = DeviceKeyVaultStub(key: "cancelada")
        let session = DeviceSession(vault: vault)
        var changes = session.pairingChanges().makeAsyncIterator()
        do {
            try await ask(session, status: 401)
            XCTFail("Deveria falhar")
        } catch {
            XCTAssertEqual(error as? FetchError, .notPaired(message: nil))
        }
        XCTAssertNil(vault.key)
        XCTAssertTrue(session.wasRevoked)
        await changes.next()

        try session.pair(with: "nova")
        XCTAssertFalse(session.wasRevoked)
        await changes.next()
    }

    func testAServerThatDoesNotAnswerKeepsTheKey() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let session = DeviceSession(vault: vault)
        try? await ask(session, status: 503)
        XCTAssertEqual(vault.key, "chave")
        XCTAssertFalse(session.wasRevoked)
    }

    /// Uma resposta atrasada chega depois de a pessoa parear de novo.
    func testALateRefusalDoesNotEraseANewKey() throws {
        let vault = DeviceKeyVaultStub()
        let session = DeviceSession(vault: vault)
        try session.pair(with: "nova")
        try session.revoke("antiga")
        XCTAssertEqual(vault.key, "nova")
        XCTAssertFalse(session.wasRevoked)
    }

    /// A recusa da chave antiga e o novo pareamento ao mesmo tempo, em qualquer ordem: a nova sempre fica.
    func testARefusalAtTheSameTimeAsAPairingKeepsTheNewKey() async throws {
        for _ in 0..<500 {
            let vault = DeviceKeyVaultStub()
            let session = DeviceSession(vault: vault)
            try session.pair(with: "antiga")
            await withTaskGroup(of: Void.self) { group in
                group.addTask { try? session.revoke("antiga") }
                group.addTask { try? session.pair(with: "nova") }
            }
            XCTAssertEqual(vault.key, "nova")
            XCTAssertFalse(session.wasRevoked)
        }
    }

    func testOnlyWhoLostTheKeyIsToldWhy() async throws {
        let session = DeviceSession(vault: DeviceKeyVaultStub())
        let client = try BFFServerStub().client()
        let service = BFFConnectionService(client: client, session: session, deviceName: "iPhone")
        let first = await ConnectionViewModel(service: service).load()
        XCTAssertNil(first)
        try session.pair(with: "chave")
        try session.revoke("chave")
        let second = await ConnectionViewModel(service: service).load()
        XCTAssertEqual(second, .failed(ConnectionError.revoked.localizedDescription))
    }

    func testTheAppAsksToConnectOnlyWithoutAKey() async throws {
        let session = DeviceSession(vault: DeviceKeyVaultStub())
        let service = BFFConnectionService(client: try BFFServerStub().client(), session: session, deviceName: "iPhone")
        let container = AppContainer(connection: service)
        XCTAssertTrue(container.needsConnection)
        let observing = Task { await container.observeConnection() }
        defer { observing.cancel() }
        try session.pair(with: "chave")
        try await waitUntil { !container.needsConnection }
        try session.forget()
        try await waitUntil { container.needsConnection }
    }
}
