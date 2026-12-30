import BankCore
import BankTestSupport
import LocalAuthentication
import XCTest
@testable import Bank
@testable import BankSettings

@MainActor
final class PairingCodeViewModelTests: XCTestCase {
    private let answer = Data(#"{"code": "ABCD-2345-EFGH", "expiresInSeconds": 600}"#.utf8)

    func testEveryCodeAsksForFaceID() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let server = BFFServerStub(status: 201, data: answer)
        let viewModel = try makeViewModel(server, vault)
        XCTAssertNil(viewModel.code)
        for count in 1...2 {
            let error = await viewModel.generate()
            XCTAssertNil(error)
            XCTAssertEqual(viewModel.code?.code, "ABCD-2345-EFGH")
            XCTAssertEqual(vault.biometricReads, count)
        }
        XCTAssertEqual(vault.reads, 2, "A chave do Face ID serve para a chamada: não há um segundo pedido")
        XCTAssertEqual(server.requests.map { $0.url?.path() }, ["/v1/devices/codes", "/v1/devices/codes"])
        XCTAssertEqual(server.requests.first?.value(forHTTPHeaderField: "Authorization"), "Bearer chave")
    }

    /// Quem está com o iPhone já aberto na mão não gera um código.
    func testWithoutFaceIDTheServerIsNotAsked() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let session = DeviceSession(vault: vault)
        _ = try await session.deviceKey()
        vault.failReading(with: .noBiometrics)
        let server = BFFServerStub(status: 201, data: answer)
        let viewModel = try makeViewModel(server, session)
        let error = await viewModel.generate()
        XCTAssertEqual(error, DeviceKeyError.noBiometrics.localizedDescription)
        XCTAssertNil(viewModel.code)
        XCTAssertTrue(server.requests.isEmpty)
    }

    func testLeavingForgetsTheCode() async throws {
        let vault = DeviceKeyVaultStub(key: "chave")
        let viewModel = try makeViewModel(BFFServerStub(status: 201, data: answer), vault)
        _ = await viewModel.generate()
        viewModel.forget()
        XCTAssertNil(viewModel.code)

        // O Face ID ainda está na tela quando a pessoa sai: o código que chega depois não pode aparecer.
        let faceID = vault.holdReading()
        async let late = viewModel.generate()
        try await waitUntil { vault.biometricReads == 2 }
        viewModel.forget()
        faceID.finish()
        _ = await late
        XCTAssertNil(viewModel.code)
    }

    /// Um segundo código cancelaria o que a pessoa já está digitando.
    func testTwoTapsAtOnceGenerateOneCode() async throws {
        let server = BFFServerStub(status: 201, data: answer)
        let viewModel = try makeViewModel(server, DeviceKeyVaultStub(key: "chave"))
        async let first = viewModel.generate()
        async let second = viewModel.generate()
        _ = await [first, second]
        XCTAssertEqual(server.requests.count, 1)
    }

    func testAKeyCancelledInTheServerIsTold() async throws {
        let viewModel = try makeViewModel(BFFServerStub(status: 401), DeviceKeyVaultStub(key: "cancelada"))
        let error = await viewModel.generate()
        XCTAssertEqual(error, ConnectionError.revoked.localizedDescription)
        XCTAssertNil(viewModel.code)
    }

    func testTheTimeLeft() {
        let now = Date()
        let code = PairingCode(code: "ABCD-2345-EFGH", expiresAt: now.addingTimeInterval(600))
        XCTAssertEqual(code.validityText(at: now.addingTimeInterval(2)), "Vale por 9:58 e só uma vez")
        XCTAssertEqual(code.validityText(at: now.addingTimeInterval(595)), "Vale por 0:05 e só uma vez")
        XCTAssertEqual(code.validityText(at: now.addingTimeInterval(600)), "Este código venceu. Gere outro.")
    }

    func testEachRefusalOfTheSystemHasItsMessage() {
        XCTAssertEqual(KeychainVault.translate(LAError(.userCancel)), .cancelled)
        XCTAssertEqual(KeychainVault.translate(LAError(.biometryNotEnrolled)), .noBiometrics)
        XCTAssertEqual(KeychainVault.translate(LAError(.biometryLockout)), .biometricsLocked)
        XCTAssertEqual(KeychainVault.translate(LAError(.authenticationFailed)), .notConfirmed)
    }

    private func makeViewModel(_ server: BFFServerStub, _ vault: DeviceKeyVaultStub) throws -> PairingCodeViewModel {
        try makeViewModel(server, DeviceSession(vault: vault))
    }

    private func makeViewModel(_ server: BFFServerStub, _ session: DeviceSession) throws -> PairingCodeViewModel {
        let client = try server.client { try await session.deviceKey() }
        return PairingCodeViewModel(service: BFFConnectionService(client: client, session: session, deviceName: "iPhone"))
    }
}
