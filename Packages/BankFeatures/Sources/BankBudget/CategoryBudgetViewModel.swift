import BankCore
import Foundation

/// De onde vem o gasto de uma categoria no mês atual.
@MainActor
final class CategoryBudgetViewModel: ObservableObject {
    @Published private(set) var detail: CategoryBudgetDetail?
    @Published private(set) var errorMessage: String?

    private let id: String
    private let repository: any BudgetRepository
    private var latestLoad = 0

    init(id: String, repository: any BudgetRepository) {
        self.id = id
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
            let newDetail = try await repository.fetchCategoryBudget(id: id)
            guard current == latestLoad else { return }
            detail = newDetail
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
