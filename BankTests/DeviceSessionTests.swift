import XCTest
@testable import Bank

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
}
