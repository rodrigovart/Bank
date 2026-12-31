import BankCore
import Foundation
import os

/// A chave enquanto o app está aberto: a pessoa se identifica uma vez, e não a cada chamada.
///
/// `lock()` é síncrono de propósito: o iOS pode congelar o app logo depois de ele sair da tela, antes de uma `Task` rodar.
final class DeviceSession: Sendable {
    private struct State {
        var key: String?
        /// Várias telas pedem a chave ao mesmo tempo, e o Face ID aparece uma vez só.
        var unlocking: Task<String?, any Error>?
        /// Muda a cada `lock()`: uma leitura que começou antes não pode devolver a chave à memória.
        var generation = 0
    }

    private let vault: any DeviceKeyVault
    private let state = OSAllocatedUnfairLock(initialState: State())
    /// Trava de quem troca a chave, na memória e no Keychain: apagar a antiga não pode se misturar com guardar a nova.
    /// Dentro dela fica se foi o servidor que recusou a última chave.
    private let pairing = OSAllocatedUnfairLock(initialState: false)
    private let broadcaster = ChangeBroadcaster()

    init(vault: any DeviceKeyVault) {
        self.vault = vault
    }

    func checkProtection() throws { try vault.checkProtection() }

    func isPaired() throws -> Bool { try vault.hasKey() }

    /// O servidor recusou a chave que estava aqui, e não foi a pessoa que desconectou.
    var wasRevoked: Bool { pairing.withLock { $0 } }

    /// Avisa quando o aparelho é pareado ou deixa de ser.
    func pairingChanges() -> AsyncStream<Void> { broadcaster.stream() }

    /// `nil` quando o aparelho não foi pareado.
    func deviceKey() async throws -> String? {
        let (key, task) = state.withLock { state -> (String?, Task<String?, any Error>?) in
            if let key = state.key { return (key, nil) }
            if let task = state.unlocking { return (nil, task) }
            let task = unlock(generation: state.generation)
            state.unlocking = task
            return (nil, task)
        }
        if let key { return key }
        return try await task?.value
    }

    /// Pede o Face ID mesmo com a chave na memória, para o que só o dono pode fazer.
    /// Quem está com o iPhone já aberto não passa daqui, nem com o código dele.
    func confirmOwner() async throws {
        let generation = state.withLock { $0.generation }
        let key = try await vault.readWithBiometrics()
        // A chave que veio poupa um segundo pedido se ela não estava na memória.
        state.withLock { if $0.generation == generation, let key { $0.key = key } }
    }

    func pair(with key: String) throws {
        try pairing.withLock { wasRevoked in
            try vault.save(key)
            state.withLock { $0 = State(key: key, generation: $0.generation + 1) }
            wasRevoked = false
        }
        broadcaster.send()
    }

    /// Apaga a chave deste aparelho. No servidor, ela continua até ser cancelada lá.
    func forget() throws {
        try pairing.withLock { _ in try eraseKey() }
        broadcaster.send()
    }

    /// O servidor não aceita mais esta chave: ela não serve para nada.
    /// Uma resposta atrasada não pode apagar a chave nova de quem já pareou de novo.
    func revoke(_ key: String) throws {
        let wasErased = try pairing.withLock { wasRevoked in
            guard state.withLock({ $0.key == key }) else { return false }
            wasRevoked = true
            try eraseKey()
            return true
        }
        if wasErased { broadcaster.send() }
    }

    /// Só com `pairing` travado.
    private func eraseKey() throws {
        lock()
        try vault.delete()
    }

    func lock() {
        state.withLock { $0 = State(generation: $0.generation + 1) }
    }

    private func unlock(generation: Int) -> Task<String?, any Error> {
        Task { [vault, state] in
            let result: Result<String?, any Error>
            do { result = .success(try await vault.read()) } catch { result = .failure(error) }
            state.withLock {
                guard $0.generation == generation else { return }
                $0.unlocking = nil
                $0.key = try? result.get()
            }
            return try result.get()
        }
    }
}
