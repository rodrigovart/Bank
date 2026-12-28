import Foundation
@testable import Bank

@MainActor
final class AuthenticatorStub: UserAuthenticator {
    var error: Error?
    var delay: Duration = .zero
    /// Roda durante a autenticação, para simular o que muda na tela enquanto ela acontece.
    var onAuthenticate: (() -> Void)?

    func authenticate(reason: String) async throws {
        try await Task.sleep(for: delay)
        onAuthenticate?()
        if let error { throw error }
    }
}
