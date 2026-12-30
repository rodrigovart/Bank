import Foundation

/// O que a tela do mês mostra: as somas do mês e a situação de cada banco hoje.
struct MonthOverview: Equatable {
    let summary: StatementSummary
    let accounts: [Account]
    /// Os cartões com fatura a pagar.
    let openInvoices: [PaymentCard]

    init(transactions: [Transaction], accounts: [Account], cards: [PaymentCard], now: Date = Date()) {
        summary = StatementSummary(transactions: transactions, month: CalendarMonth(containing: now))
        self.accounts = accounts
        openInvoices = cards.filter { $0.invoiceAmount > 0 }
    }

    var accountsTotal: Decimal { accounts.reduce(0) { $0 + $1.balance } }
    var invoicesTotal: Decimal { openInvoices.reduce(0) { $0 + $1.invoiceAmount } }
}
