import Foundation

/// O que a aba Bancos mostra: a situação de cada banco hoje.
public struct ConnectedBanks: Equatable, Sendable {
    /// Só o que está em real.
    public let total: Decimal
    public let banks: [ConnectedBank]
    /// As faturas de algum cartão não puderam ser lidas agora.
    public var isIncomplete = false

    public init(total: Decimal, banks: [ConnectedBank], isIncomplete: Bool = false) {
        self.total = total
        self.banks = banks
        self.isIncomplete = isIncomplete
    }

    /// Só o que está em real.
    public var invoicesTotal: Decimal {
        banks.flatMap(\.cards).compactMap(\.invoice)
            .filter { $0.currency == CurrencyFormatter.realCode }.reduce(0) { $0 + $1.amount }
    }
}

public struct ConnectedBank: Identifiable, Equatable, Sendable {
    public enum State: Sendable {
        case connected, updating
        /// O banco não mandou dados novos.
        case outdated
        /// A autorização venceu ou foi cancelada: sem outra, os dados param no tempo.
        case needsReconnection
    }

    public let id: String
    public let name: String
    public var state = State.connected
    /// `nil` antes da primeira leitura.
    public var updatedAt: Date?
    public let accounts: [AccountBalance]
    public let cards: [CardStatus]

    public init(
        id: String, name: String, state: State = State.connected, updatedAt: Date? = nil, accounts: [AccountBalance],
        cards: [CardStatus]
    ) {
        self.id = id
        self.name = name
        self.state = state
        self.updatedAt = updatedAt
        self.accounts = accounts
        self.cards = cards
    }
}

public struct CardStatus: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    /// O banco pode não informar.
    public var limit: Decimal?
    /// Inclui parcelas futuras: não é o valor da fatura.
    public var usedLimit: Decimal?
    public var currency = CurrencyFormatter.realCode
    /// `nil` quando não há fatura fechada para pagar.
    public var invoice: CardInvoice?

    public init(
        id: UUID, name: String, limit: Decimal? = nil, usedLimit: Decimal? = nil,
        currency: String = CurrencyFormatter.realCode, invoice: CardInvoice? = nil
    ) {
        self.id = id
        self.name = name
        self.limit = limit
        self.usedLimit = usedLimit
        self.currency = currency
        self.invoice = invoice
    }

    /// De 0 a 1. `nil` sem os dois valores.
    public var usedLimitFraction: Double? {
        guard let limit, let usedLimit, limit > 0 else { return nil }
        return min(max(NSDecimalNumber(decimal: usedLimit / limit).doubleValue, 0), 1)
    }
}
