import BankCore
import XCTest
@testable import Bank
@testable import BankSettings

@MainActor
final class ConnectionViewModelTests: XCTestCase {
    private let code = "ABCDEFGHJKMN"
    private let refusal = Data(#"{"error": "Código errado ou vencido. Gere outro."}"#.utf8)
    private let token = Data(#"{"token": "chave-nova"}"#.utf8)

    func testPairsAndKeepsTheKey() async throws {
        let vault = DeviceKeyVaultStub()
        let server = BFFServerStub(status: 201, data: token)
        let viewModel = try makeViewModel(server, vault)
        _ = await viewModel.load()
        XCTAssertEqual(viewModel.state, .unpaired)
        viewModel.code = code
        let result = await viewModel.pair()
        XCTAssertEqual(result, .paired)
        XCTAssertEqual(viewModel.state, .paired)
        XCTAssertEqual(viewModel.code, "")
        XCTAssertEqual(vault.key, "chave-nova")
    }

    func testAWrongCodeIsShownInTheField() async throws {
        let vault = DeviceKeyVaultStub()
        let viewModel = try makeViewModel(BFFServerStub(status: 401, data: refusal), vault)
        viewModel.code = "ERRADAERRADA"
        let result = await viewModel.pair()
        XCTAssertNil(result)
        XCTAssertEqual(viewModel.codeError, "Código errado ou vencido. Gere outro.")
        XCTAssertNil(vault.key)
        viewModel.code = "OUTRO"
        XCTAssertNil(viewModel.codeError)
    }

    func testAnIncompleteCodeDoesNotReachTheServer() async throws {
        let server = BFFServerStub()
        let viewModel = try makeViewModel(server, DeviceKeyVaultStub())
        _ = await viewModel.pair()
        XCTAssertEqual(viewModel.codeError, "Digite o código.")
        viewModel.code = "ABCD"
        _ = await viewModel.pair()
        XCTAssertEqual(viewModel.codeError, "O código tem 12 letras e números.")
        XCTAssertTrue(server.requests.isEmpty)
    }

    /// O código só vale uma vez: gastá-lo e não conseguir guardar a chave obrigaria a gerar outro.
    func testWithoutAPasscodeTheCodeIsNotSpent() async throws {
        let server = BFFServerStub(status: 201, data: token)
        let vault = DeviceKeyVaultStub()
        vault.failProtection(with: .noPasscode)
        let viewModel = try makeViewModel(server, vault)
        viewModel.code = code
        let result = await viewModel.pair()
        XCTAssertEqual(result, .failed(DeviceKeyError.noPasscode.localizedDescription))
        XCTAssertTrue(server.requests.isEmpty)
    }

    /// "Tente de novo" enganaria: o mesmo código seria recusado.
    func testAKeyThatCannotBeSavedAsksForAnotherCode() async throws {
        let vault = DeviceKeyVaultStub()
        vault.failSaving(with: .keychain(-34018))
        let viewModel = try makeViewModel(BFFServerStub(status: 201, data: token), vault)
        _ = await viewModel.load()
        viewModel.code = code
        let result = await viewModel.pair()
        XCTAssertNil(result)
        XCTAssertEqual(viewModel.codeError, ConnectionError.keyNotSaved.localizedDescription)
        XCTAssertEqual(viewModel.state, .unpaired)
    }

    func testTwoTapsAtOnceSpendTheCodeOnce() async throws {
        let server = BFFServerStub(status: 201, data: token)
        let viewModel = try makeViewModel(server, DeviceKeyVaultStub())
        viewModel.code = code
        async let first = viewModel.pair()
        async let second = viewModel.pair()
        let results = await [first, second]
        XCTAssertEqual(results.compactMap { $0 }, [.paired])
        XCTAssertEqual(server.requests.count, 1)
    }

    func testAKeyCancelledInTheServerLeavesTheDevice() async throws {
        let vault = DeviceKeyVaultStub(key: "cancelada")
        let viewModel = try makeViewModel(BFFServerStub(status: 401), vault)
        _ = await viewModel.load()
        XCTAssertEqual(viewModel.state, .paired)
        guard case .failed = await viewModel.check() else { return XCTFail("A chave não vale mais") }
        XCTAssertEqual(viewModel.state, .unpaired)
        XCTAssertNil(vault.key)
    }

    /// Fora do ar não é o mesmo que cancelada: apagar a chave obrigaria a parear de novo à toa.
    func testAServerThatDoesNotAnswerKeepsTheKey() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let viewModel = try makeViewModel(BFFServerStub(status: 503), vault)
        _ = await viewModel.load()
        guard case .failed = await viewModel.check() else { return XCTFail("O servidor não respondeu") }
        XCTAssertEqual(viewModel.state, .paired)
        XCTAssertEqual(vault.key, "chave")
    }

    func testChecksAndDisconnects() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let server = try BFFServerStub(fixture: "banks")
        let viewModel = try makeViewModel(server, vault)
        let check = await viewModel.check()
        XCTAssertEqual(check, .working)
        XCTAssertEqual(server.requests.first?.value(forHTTPHeaderField: "Authorization"), "Bearer chave")
        let end = await viewModel.disconnect()
        XCTAssertEqual(end, .disconnected)
        XCTAssertNil(vault.key)
    }

    func testTheAddressComesFromTheLocalFile() {
        XCTAssertNil(BFFAddress.url(from: nil))
        XCTAssertNil(BFFAddress.url(from: "  "))
        XCTAssertEqual(BFFAddress.url(from: "https://bff.exemplo")?.host(), "bff.exemplo")
    }

    private func makeViewModel(_ server: BFFServerStub, _ vault: DeviceKeyVaultStub) throws -> ConnectionViewModel {
        let session = DeviceSession(vault: vault)
        let client = try server.client { try await session.deviceKey() }
        return ConnectionViewModel(service: BFFConnectionService(client: client, session: session, deviceName: "iPhone"))
    }
}
