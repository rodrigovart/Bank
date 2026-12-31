import Foundation

/// O Extrato de um mês.
public struct MonthStatement: Equatable, Sendable {
    public let month: CalendarMonth
    /// Os que dá para escolher, do mais novo ao mais antigo. Tem sempre o atual.
    public let months: [CalendarMonth]
    public let transactions: [Transaction]
    /// Alguma parte, como o nome dos bancos, não pôde ser lida agora.
    public var isIncomplete = false

    public init(month: CalendarMonth, months: [CalendarMonth], transactions: [Transaction], isIncomplete: Bool = false) {
        self.month = month
        self.months = months
        self.transactions = transactions
        self.isIncomplete = isIncomplete
    }
}

/// O que a busca achou, em todos os meses.
public struct StatementSearch: Equatable, Sendable {
    public static let maximumTextLength = 100

    public let transactions: [Transaction]
    /// Há mais do que coube na resposta.
    public var hasMore = false
    public var isIncomplete = false

    public init(transactions: [Transaction], hasMore: Bool = false, isIncomplete: Bool = false) {
        self.transactions = transactions
        self.hasMore = hasMore
        self.isIncomplete = isIncomplete
    }
}
