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

    func load() async {
        isLoading = true
        errorMessage = nil
        do {
            async let account = repository.fetchAccount()
            async let transactions = repository.fetchTransactions()
            self.account = try await account
            self.recentTransactions = Array(try await transactions.prefix(3))
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
