import Foundation

@MainActor
final class StatementViewModel: ObservableObject {
    @Published private(set) var transactions: [Transaction] = []
    @Published var selectedKind: TransactionKind?
    @Published var searchText = ""
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: BankRepository

    init(repository: BankRepository) {
        self.repository = repository
    }

    var filteredTransactions: [Transaction] {
        transactions.filter { transaction in
            let matchesKind = selectedKind == nil || transaction.kind == selectedKind
            let matchesSearch = searchText.isEmpty ||
                transaction.title.localizedStandardContains(searchText) ||
                transaction.category.rawValue.localizedStandardContains(searchText)
            return matchesKind && matchesSearch
        }
    }

    var sections: [StatementSection] {
        StatementSection.group(filteredTransactions)
    }

    /// Considera todas as transações, sem o filtro e a busca da lista.
    var summary: StatementSummary {
        StatementSummary(transactions: transactions)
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
            transactions = try await repository.fetchTransactions()
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
