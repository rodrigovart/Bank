import BankCore
import Foundation

@MainActor
final class BanksViewModel: ObservableObject {
    @Published private(set) var overview: ConnectedBanks?
    @Published private(set) var errorMessage: String?

    private let repository: any BanksRepository
    private var latestLoad = 0

    init(repository: any BanksRepository) {
        self.repository = repository
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// Duas cargas podem se cruzar, como "Tentar novamente" e um aviso de mudança: só a mais nova vale.
    func load() async {
        latestLoad += 1
        let current = latestLoad
        do {
            let newOverview = try await repository.fetchBanks()
            guard current == latestLoad else { return }
            overview = newOverview
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}

extension ConnectedBank {
    /// A situação, para embaixo do nome do banco.
    func stateText(now: Date = Date()) -> String {
        let day = updatedAt.map { date in
            let title = date.dayTitle(now: now)
            return ["Hoje", "Ontem"].contains(title) ? title.lowercased() : "em \(title)"
        }
        switch state {
        case .connected: return day.map { "Atualizado \($0)" } ?? "Esperando os primeiros dados"
        case .updating: return "Atualizando agora"
        case .outdated: return day.map { "Sem dados novos. Atualizado \($0)" } ?? "Sem dados novos"
        case .needsReconnection: return day.map { "Precisa reconectar. Atualizado \($0)" } ?? "Precisa reconectar"
        }
    }
}
