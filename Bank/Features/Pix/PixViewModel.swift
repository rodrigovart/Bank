import Foundation

@MainActor
final class PixViewModel: ObservableObject {
    @Published var key = ""
    @Published var amount: Decimal = 0
    @Published private(set) var isSending = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var sentTransaction: Transaction?

    private let repository: BankRepository

    init(repository: BankRepository) {
        self.repository = repository
    }

    var canSend: Bool {
        PixValidator.isValid(key: key) && amount > 0 && !isSending
    }

    func send() async {
        isSending = true
        errorMessage = nil
        do {
            sentTransaction = try await repository.sendPix(key: key, amount: amount)
        } catch {
            errorMessage = error.localizedDescription
        }
        isSending = false
    }
}
