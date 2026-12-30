import Foundation

/// O mês atual e a situação dos bancos.
protocol HomeRepository: Sendable {
    func fetchHome() async throws -> MonthOverview

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
