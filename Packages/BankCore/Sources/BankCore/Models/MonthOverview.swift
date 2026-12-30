import Foundation

/// O que a tela do mês mostra: as somas do mês e a situação de cada banco hoje.
public struct MonthOverview: Equatable, Sendable {
    public let month: CalendarMonth
    /// `nil` quando os lançamentos não puderam ser lidos agora: a tela avisa, e nunca mostra zero no lugar.
    public let summary: StatementSummary?
    /// `nil` quando os bancos não puderam ser lidos agora.
    public let banks: BanksOverview?
    /// Alguma outra parte, como o nome das categorias, não pôde ser lida agora.
    public var isIncomplete = false

    public init(month: CalendarMonth, summary: StatementSummary?, banks: BanksOverview?, isIncomplete: Bool = false) {
        self.month = month
        self.summary = summary
        self.banks = banks
        self.isIncomplete = isIncomplete
    }
}

public struct BanksOverview: Equatable, Sendable {
    /// Só o que está em real.
    public let total: Decimal
    public let accounts: [AccountBalance]
    public let invoices: [CardInvoice]
    /// Os bancos que não mandaram dados novos: o saldo deles é o da última leitura.
    public var outdatedBanks: [String] = []

    public init(total: Decimal, accounts: [AccountBalance], invoices: [CardInvoice], outdatedBanks: [String] = []) {
        self.total = total
        self.accounts = accounts
        self.invoices = invoices
        self.outdatedBanks = outdatedBanks
    }

    /// Só o que está em real.
    public var invoicesTotal: Decimal {
        invoices.filter { $0.currency == CurrencyFormatter.realCode }.reduce(0) { $0 + $1.amount }
    }
}

public struct AccountBalance: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let bank: String
    /// O que diferencia duas contas do mesmo banco.
    public let name: String
    public let amount: Decimal
    public var currency = CurrencyFormatter.realCode

    public init(id: UUID, bank: String, name: String, amount: Decimal, currency: String = CurrencyFormatter.realCode) {
        self.id = id
        self.bank = bank
        self.name = name
        self.amount = amount
        self.currency = currency
    }
}

/// A fatura que vem.
public struct CardInvoice: Identifiable, Equatable, Sendable {
    /// O do cartão.
    public let id: UUID
    public let bank: String
    public let cardName: String
    public let amount: Decimal
    public var currency = CurrencyFormatter.realCode
    /// `nil` quando o app não sabe o dia.
    public var dueDate: Date?

    public init(
        id: UUID, bank: String, cardName: String, amount: Decimal, currency: String = CurrencyFormatter.realCode,
        dueDate: Date? = nil
    ) {
        self.id = id
        self.bank = bank
        self.cardName = cardName
        self.amount = amount
        self.currency = currency
        self.dueDate = dueDate
    }
}
