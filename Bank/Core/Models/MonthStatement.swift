import Foundation

/// O Extrato de um mês.
struct MonthStatement: Equatable {
    let month: CalendarMonth
    /// Os que dá para escolher, do mais novo ao mais antigo. Tem sempre o atual.
    let months: [CalendarMonth]
    let transactions: [Transaction]
    /// Alguma parte, como o nome dos bancos, não pôde ser lida agora.
    var isIncomplete = false
}

/// O que a busca achou, em todos os meses.
struct StatementSearch: Equatable {
    static let maximumTextLength = 100

    let transactions: [Transaction]
    /// Há mais do que coube na resposta.
    var hasMore = false
    var isIncomplete = false
}
