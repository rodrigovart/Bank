import Foundation
// O `LAContext` não é `Sendable`, mas aqui só uma thread o usa de cada vez: ele é entregue à leitura e não é mais tocado.
@preconcurrency import LocalAuthentication

/// A chave no Keychain, só neste aparelho e liberada por Face ID, Touch ID ou pelo código do iPhone.
///
/// Quem confere a pessoa é o sistema, ao entregar a chave: não há um "sim ou não" no app que alguém possa pular.
/// Se a pessoa tira o código do iPhone, o sistema apaga a chave.
struct KeychainVault: DeviceKeyVault {
    /// Cada servidor tem a sua chave: trocar de endereço não manda a de um para o outro.
    let server: URL

    func checkProtection() throws {
        #if !targetEnvironment(simulator)
        guard LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { throw DeviceKeyError.noPasscode }
        #endif
    }

    func hasKey() throws -> Bool {
        let context = LAContext()
        context.interactionNotAllowed = true
        let status = SecItemCopyMatching(query([kSecUseAuthenticationContext: context]), nil)
        switch status {
        // A chave está lá, e só não veio porque ninguém se identificou.
        case errSecSuccess, errSecInteractionNotAllowed: return true
        case errSecItemNotFound: return false
        default: throw DeviceKeyError.keychain(status)
        }
    }

    func read() async throws -> String? {
        let context = LAContext()
        context.localizedReason = "Abrir seus dados"
        return try await read(with: context)
    }

    func readWithBiometrics() async throws -> String? {
        let context = LAContext()
        #if !targetEnvironment(simulator)
        // Sem o botão de usar o código do iPhone.
        context.localizedFallbackTitle = ""
        do {
            try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Gerar um código de conexão")
        } catch {
            throw Self.translate(error)
        }
        #endif
        // Quem entrega a chave continua sendo o sistema, que aceita a identificação que acabou de acontecer.
        return try await read(with: context)
    }

    static func translate(_ error: any Error) -> DeviceKeyError {
        switch (error as? LAError)?.code {
        case .userCancel, .appCancel, .systemCancel: .cancelled
        case .biometryNotAvailable, .biometryNotEnrolled, .passcodeNotSet: .noBiometrics
        case .biometryLockout: .biometricsLocked
        default: .notConfirmed
        }
    }

    private func read(with context: LAContext) async throws -> String? {
        // O Keychain segura a thread enquanto o Face ID está na tela. As do async/await são poucas e não podem parar.
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try readBlocking(context) })
            }
        }
    }

    func save(_ key: String) throws {
        try delete()
        let status = SecItemAdd(query([kSecValueData: Data(key.utf8)]).adding(try protection()), nil)
        guard status == errSecSuccess else { throw DeviceKeyError.keychain(status) }
    }

    func delete() throws {
        let status = SecItemDelete(query())
        guard status == errSecSuccess || status == errSecItemNotFound else { throw DeviceKeyError.keychain(status) }
    }

    private func readBlocking(_ context: LAContext) throws -> String? {
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query([kSecReturnData: true, kSecUseAuthenticationContext: context]), &item)
        switch status {
        case errSecSuccess: return (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
        case errSecItemNotFound: return nil
        case errSecUserCanceled: throw DeviceKeyError.cancelled
        case errSecAuthFailed: throw DeviceKeyError.notConfirmed
        default: throw DeviceKeyError.keychain(status)
        }
    }

    private func query(_ more: [CFString: Any] = [:]) -> CFDictionary {
        let base: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.rodrigovart.Bank.device-key",
            kSecAttrAccount: server.absoluteString,
        ]
        return base.merging(more) { $1 } as CFDictionary
    }

    private func protection() throws -> [CFString: Any] {
        #if targetEnvironment(simulator)
        // O simulador não tem código, e o Keychain recusaria a chave.
        return [kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        #else
        var error: Unmanaged<CFError>?
        guard let control = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .userPresence, &error
        ) else {
            error?.release()
            throw DeviceKeyError.keychain(errSecParam)
        }
        return [kSecAttrAccessControl: control]
        #endif
    }
}

private extension CFDictionary {
    func adding(_ more: [CFString: Any]) -> CFDictionary {
        ((self as? [CFString: Any]) ?? [:]).merging(more) { $1 } as CFDictionary
    }
}
