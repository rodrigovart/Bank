import BankCore
import Foundation

/// O orçamento do mês atual, por categoria.
@MainActor
final class BudgetViewModel: ObservableObject {
    @Published private(set) var budget: MonthBudget?
    @Published private(set) var errorMessage: String?

    private let repository: any BudgetRepository
    private var latestLoad = 0

    init(repository: any BudgetRepository) {
        self.repository = repository
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// O valor por dia muda à meia-noite, sem nenhum dado mudar.
    func observeDays() async {
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in }) {
            await load()
        }
    }

    /// Duas cargas podem se cruzar, como "Tentar novamente" e um aviso de mudança: só a mais nova vale.
    func load() async {
        latestLoad += 1
        let current = latestLoad
        do {
            let newBudget = try await repository.fetchBudget()
            guard current == latestLoad else { return }
            budget = newBudget
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
