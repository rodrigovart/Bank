import Foundation

/// O que a tela do mês mostra: as somas do mês e a situação de cada banco hoje.
struct MonthOverview: Equatable {
    let month: CalendarMonth
    /// `nil` quando os lançamentos não puderam ser lidos agora: a tela avisa, e nunca mostra zero no lugar.
    let summary: StatementSummary?
    /// `nil` quando os bancos não puderam ser lidos agora.
    let banks: BanksOverview?
    /// Alguma outra parte, como o nome das categorias, não pôde ser lida agora.
    var isIncomplete = false
}

struct BanksOverview: Equatable {
    /// Só o que está em real.
    let total: Decimal
    let accounts: [AccountBalance]
    let invoices: [CardInvoice]
    /// Os bancos que não mandaram dados novos: o saldo deles é o da última leitura.
    var outdatedBanks: [String] = []

    /// Só o que está em real.
    var invoicesTotal: Decimal {
        invoices.filter { $0.currency == CurrencyFormatter.realCode }.reduce(0) { $0 + $1.amount }
    }
}

struct AccountBalance: Identifiable, Equatable {
    let id: UUID
    let bank: String
    /// O que diferencia duas contas do mesmo banco.
    let name: String
    let amount: Decimal
    var currency = CurrencyFormatter.realCode
}

/// A fatura que vem.
struct CardInvoice: Identifiable, Equatable {
    /// O do cartão.
    let id: UUID
    let bank: String
    let cardName: String
    let amount: Decimal
    var currency = CurrencyFormatter.realCode
    /// `nil` quando o app não sabe o dia.
    var dueDate: Date?
}
