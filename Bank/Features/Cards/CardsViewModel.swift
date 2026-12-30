import Foundation

@MainActor
final class CardsViewModel: ObservableObject {
    @Published private(set) var cards: [PaymentCard] = []
    @Published var selectedID: PaymentCard.ID?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: any BankRepository
    private var latestLoad = 0

    init(repository: any BankRepository) {
        self.repository = repository
    }

    var selectedCard: PaymentCard? {
        cards.first { $0.id == selectedID } ?? cards.first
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
        isLoading = true
        defer { if current == latestLoad { isLoading = false } }
        do {
            let newCards = try await repository.fetchCards()
            guard current == latestLoad else { return }
            cards = newCards
            if selectedID == nil { selectedID = cards.first?.id }
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
