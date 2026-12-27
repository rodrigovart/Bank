import Foundation
import LocalAuthentication

enum AuthenticationError: LocalizedError {
    case cancelled
    case failed
    case unavailable

    var errorDescription: String? {
        switch self {
        case .cancelled: return nil
        case .failed: return "Não conseguimos confirmar que é você. Tente novamente."
        case .unavailable: return "Ative o Face ID, o Touch ID ou o código do iPhone para enviar um Pix."
        }
    }
}

/// Confirma que quem está usando o app é o dono do aparelho.
protocol UserAuthenticator: Sendable {
    func authenticate(reason: String) async throws
}

/// Usa biometria e, se ela falhar, o código do aparelho.
struct DeviceAuthenticator: UserAuthenticator {
    func authenticate(reason: String) async throws {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            #if targetEnvironment(simulator)
            return // O simulador não tem código; sem isto, o fluxo não poderia ser demonstrado.
            #else
            throw AuthenticationError.unavailable
            #endif
        }

        do {
            guard try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) else {
                throw AuthenticationError.failed
            }
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .appCancel, .systemCancel: throw AuthenticationError.cancelled
            default: throw AuthenticationError.failed
            }
        }
    }
}
