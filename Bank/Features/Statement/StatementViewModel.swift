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
                transaction.title.localizedCaseInsensitiveContains(searchText)
            return matchesKind && matchesSearch
        }
    }

    func load() async {
        isLoading = true
        do {
            transactions = try await repository.fetchTransactions()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
