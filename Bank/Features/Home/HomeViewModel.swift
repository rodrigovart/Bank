import Foundation

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var account: Account?
    @Published private(set) var recentTransactions: [Transaction] = []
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
            async let account = repository.fetchAccount()
            async let transactions = repository.fetchTransactions()
            self.account = try await account
            self.recentTransactions = Array(try await transactions.prefix(3))
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
