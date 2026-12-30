import Foundation

/// Contrato para enviar um Pix.
protocol PixRepository: Sendable {
    func findRecipient(key: PixKey) async throws -> PixRecipient
    func sendPix(to recipient: PixRecipient, amount: Decimal) async throws -> Transaction
}
