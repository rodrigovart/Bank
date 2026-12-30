import Foundation

/// O Extrato tirado do banco local. Sai junto com o SwiftData, quando todas as telas lerem do servidor.
struct LocalStatementRepository: StatementRepository {
    let bank: any BankRepository

    func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement {
        let transactions = try await bank.fetchTransactions()
        var months = [CalendarMonth(containing: Date())]
        // Perguntar o mês ao calendário a cada transação pesa em um histórico longo: só quando ele muda.
        for transaction in transactions where !(months.last?.contains(transaction.date) ?? false) {
            months.append(CalendarMonth(containing: transaction.date))
        }
        return MonthStatement(
            month: month,
            months: Set(months).sorted(by: >),
            transactions: transactions.filter { month.contains($0.date) }
        )
    }

    func searchTransactions(_ text: String) async throws -> StatementSearch {
        StatementSearch(transactions: try await bank.fetchTransactions().filter {
            $0.title.localizedStandardContains(text) || $0.label.localizedStandardContains(text)
                || $0.source?.name.localizedStandardContains(text) == true
        })
    }

    func changes() -> AsyncStream<Void> { bank.changes() }
}
