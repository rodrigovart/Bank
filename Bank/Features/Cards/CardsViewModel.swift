import Foundation

enum CardBlockResult: Equatable {
    case blocked, unblocked, failed(String)
}

@MainActor
final class CardsViewModel: ObservableObject {
    @Published private(set) var cards: [PaymentCard] = []
    @Published var selectedID: PaymentCard.ID?
    @Published private(set) var isLoading = false
    @Published private(set) var isUpdating = false
    @Published private(set) var errorMessage: String?

    private let repository: any BankRepository & CardRepository
    private let authenticator: UserAuthenticator
    private var latestLoad = 0

    init(repository: any BankRepository & CardRepository, authenticator: UserAuthenticator) {
        self.repository = repository
        self.authenticator = authenticator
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

    /// Desbloquear pede a confirmação de quem é o dono: o aparelho pode estar aberto na mão de outra pessoa.
    /// Bloquear não pede, porque quem perdeu o cartão tem pressa.
    ///
    /// Recebe o cartão em vez de ler `selectedCard`: a seleção pode mudar entre o toque e a execução.
    /// Devolve `nil` quando não há o que contar: já havia uma mudança em andamento ou ela foi cancelada.
    func setBlocked(_ isBlocked: Bool, cardID: PaymentCard.ID) async -> CardBlockResult? {
        guard !isUpdating else { return nil }
        isUpdating = true
        defer { isUpdating = false }
        do {
            if !isBlocked {
                try await authenticator.authenticate(reason: "Confirme para desbloquear o cartão.")
            }
            let updated = try await repository.setCard(id: cardID, isBlocked: isBlocked)
            cards = cards.map { $0.id == updated.id ? updated : $0 }
            return updated.isBlocked ? .blocked : .unblocked
        } catch AuthenticationError.cancelled {
            return nil
        } catch is CancellationError {
            return nil
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
