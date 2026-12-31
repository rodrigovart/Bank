import Foundation

/// Os últimos 12 meses.
public protocol YearRepository: Sendable {
    func fetchYear() async throws -> YearOverview

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
