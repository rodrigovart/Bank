import Foundation

/// As contas e os cartões de cada banco.
public protocol BanksRepository: Sendable {
    func fetchBanks() async throws -> ConnectedBanks

    /// Emite um aviso sempre que algum dado do banco muda.
    func changes() -> AsyncStream<Void>
}
