import Foundation

/// Contrato de leitura do Extrato: um mês por vez, ou uma busca em todos.
public protocol StatementRepository: Sendable {
    func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement
    func searchTransactions(_ text: String) async throws -> StatementSearch

    /// Emite um aviso sempre que algum lançamento muda.
    func changes() -> AsyncStream<Void>
}
