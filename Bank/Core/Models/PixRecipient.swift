import Foundation

/// Quem vai receber o Pix, como aparece na tela de revisão.
struct PixRecipient: Hashable, Sendable {
    let name: String
    let institution: String
    let key: PixKey
}

struct PixReceipt: Equatable, Sendable {
    let transaction: Transaction
    let recipient: PixRecipient
}
