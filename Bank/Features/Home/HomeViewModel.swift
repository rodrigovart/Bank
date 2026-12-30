import BankCore
import Foundation

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var overview: MonthOverview?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: any HomeRepository
    private var latestLoad = 0

    init(repository: any HomeRepository) {
        self.repository = repository
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// Com o app aberto, ou parado em segundo plano, o mês pode virar sem nenhum dado mudar.
    func observeDays() async {
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in }) {
            await load()
        }
    }

    /// Duas cargas podem se cruzar, como "Tentar novamente" e um aviso de mudança: só a mais nova vale.
    func load() async {
        latestLoad += 1
        let current = latestLoad
        isLoading = true
        defer { if current == latestLoad { isLoading = false } }
        do {
            let newOverview = try await repository.fetchHome()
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
