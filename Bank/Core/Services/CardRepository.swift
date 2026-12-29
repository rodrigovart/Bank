import Foundation

/// Contrato para bloquear e desbloquear um cartão.
protocol CardRepository: Sendable {
    func setCard(id: UUID, isBlocked: Bool) async throws -> PaymentCard
}
