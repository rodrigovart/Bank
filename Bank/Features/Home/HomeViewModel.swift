import Foundation

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var overview: MonthOverview?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: BankRepository
    private let now: () -> Date
    private var latestLoad = 0

    init(repository: BankRepository, now: @escaping () -> Date = Date.init) {
        self.repository = repository
        self.now = now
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
            async let transactions = repository.fetchTransactions()
            async let accounts = repository.fetchAccounts()
            async let cards = repository.fetchCards()
            let (newTransactions, newAccounts, newCards) = try await (transactions, accounts, cards)
            guard current == latestLoad else { return }
            overview = MonthOverview(transactions: newTransactions, accounts: newAccounts, cards: newCards, now: now())
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
