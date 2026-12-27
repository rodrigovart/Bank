import Foundation

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var account: Account?
    @Published private(set) var recentTransactions: [Transaction] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: BankRepository
    private var latestLoad = 0

    init(repository: BankRepository) {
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
        isLoading = true
        defer { if current == latestLoad { isLoading = false } }
        do {
            async let account = repository.fetchAccount()
            async let transactions = repository.fetchTransactions()
            let (newAccount, newTransactions) = try await (account, transactions)
            guard current == latestLoad else { return }
            self.account = newAccount
            recentTransactions = Array(newTransactions.prefix(5))
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
