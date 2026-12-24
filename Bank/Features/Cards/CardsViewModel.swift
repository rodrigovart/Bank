import Foundation

@MainActor
final class CardsViewModel: ObservableObject {
    @Published private(set) var cards: [BankCard] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: BankRepository

    init(repository: BankRepository) {
        self.repository = repository
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            cards = try await repository.fetchCards()
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
