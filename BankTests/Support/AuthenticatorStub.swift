import Foundation
@testable import Bank

final class AuthenticatorStub: UserAuthenticator, @unchecked Sendable {
    var error: Error?
    var delay: Duration = .zero

    func authenticate(reason: String) async throws {
        try await Task.sleep(for: delay)
        if let error { throw error }
    }
}
