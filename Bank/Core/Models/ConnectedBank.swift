import Foundation

/// O que a aba Bancos mostra: a situação de cada banco hoje.
struct ConnectedBanks: Equatable {
    /// Só o que está em real.
    let total: Decimal
    let banks: [ConnectedBank]
    /// As faturas de algum cartão não puderam ser lidas agora.
    var isIncomplete = false

    /// Só o que está em real.
    var invoicesTotal: Decimal {
        banks.flatMap(\.cards).compactMap(\.invoice)
            .filter { $0.currency == CurrencyFormatter.realCode }.reduce(0) { $0 + $1.amount }
    }
}

struct ConnectedBank: Identifiable, Equatable {
    enum State {
        case connected, updating
        /// O banco não mandou dados novos.
        case outdated
        /// A autorização venceu ou foi cancelada: sem outra, os dados param no tempo.
        case needsReconnection
    }

    let id: String
    let name: String
    var state = State.connected
    /// `nil` antes da primeira leitura.
    var updatedAt: Date?
    let accounts: [AccountBalance]
    let cards: [CardStatus]
}

struct CardStatus: Identifiable, Equatable {
    let id: UUID
    let name: String
    /// O banco pode não informar.
    var limit: Decimal?
    /// Inclui parcelas futuras: não é o valor da fatura.
    var usedLimit: Decimal?
    var currency = CurrencyFormatter.realCode
    /// `nil` quando não há fatura fechada para pagar.
    var invoice: CardInvoice?

    /// De 0 a 1. `nil` sem os dois valores.
    var usedLimitFraction: Double? {
        guard let limit, let usedLimit, limit > 0 else { return nil }
        return min(max(NSDecimalNumber(decimal: usedLimit / limit).doubleValue, 0), 1)
    }
}
