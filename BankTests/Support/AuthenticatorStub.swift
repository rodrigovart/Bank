import Foundation
@testable import Bank

final class AuthenticatorStub: UserAuthenticator, @unchecked Sendable {
    var error: Error?
    var delay: Duration = .zero
    /// Roda durante a autenticação, para simular o que muda na tela enquanto ela acontece.
    var onAuthenticate: (@MainActor () -> Void)?

    func authenticate(reason: String) async throws {
        try await Task.sleep(for: delay)
        await onAuthenticate?()
        if let error { throw error }
    }
}
