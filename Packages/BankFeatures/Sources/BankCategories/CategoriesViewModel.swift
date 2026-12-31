import BankCore
import Foundation

@MainActor
final class CategoriesViewModel: ObservableObject {
    @Published private(set) var categories: [TransactionCategory] = []
    @Published private(set) var errorMessage: String?

    private let repository: CategoryRepository
    private var latestLoad = 0

    init(repository: CategoryRepository) {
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
            let newCategories = try await repository.fetchCategories()
            guard current == latestLoad else { return }
            categories = newCategories
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
