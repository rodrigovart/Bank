import Foundation
import os
@testable import Bank

final class DeviceKeyVaultStub: DeviceKeyVault {
    private struct State {
        var key: String?
        var reads = 0
        var biometricReads = 0
        var protectionError: DeviceKeyError?
        var readError: DeviceKeyError?
        var saveError: DeviceKeyError?
        var gate: AsyncStream<Void>?
    }

    private let state: OSAllocatedUnfairLock<State>

    init(key: String? = nil) {
        state = OSAllocatedUnfairLock(initialState: State(key: key))
    }

    var key: String? { state.withLock { $0.key } }
    /// Quantas vezes a pessoa precisou se identificar.
    var reads: Int { state.withLock { $0.reads } }

    /// Quantas vezes só o Face ID serviu.
    var biometricReads: Int { state.withLock { $0.biometricReads } }

    func failProtection(with error: DeviceKeyError) { state.withLock { $0.protectionError = error } }
    func failSaving(with error: DeviceKeyError) { state.withLock { $0.saveError = error } }
    func failReading(with error: DeviceKeyError?) { state.withLock { $0.readError = error } }

    /// A leitura fica parada, como o Face ID na tela, até a continuação terminar.
    func holdReading() -> AsyncStream<Void>.Continuation {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        state.withLock { $0.gate = stream }
        return continuation
    }

    func checkProtection() throws {
        if let error = state.withLock({ $0.protectionError }) { throw error }
    }

    func hasKey() throws -> Bool { key != nil }

    func read() async throws -> String? {
        let (gate, error, key) = state.withLock { state in
            state.reads += 1
            return (state.gate, state.readError, state.key)
        }
        if let gate { for await _ in gate {} }
        if let error { throw error }
        return key
    }

    func readWithBiometrics() async throws -> String? {
        state.withLock { $0.biometricReads += 1 }
        return try await read()
    }

    func save(_ key: String) throws {
        if let error = state.withLock({ $0.saveError }) { throw error }
        state.withLock { $0.key = key }
    }

    func delete() throws { state.withLock { $0.key = nil } }
}
