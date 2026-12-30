import Foundation

enum PixStep: Hashable {
    case amount, review
}

/// Conduz o envio: chave, valor, revisão e comprovante.
@MainActor
final class PixViewModel: ObservableObject {
    @Published var path: [PixStep] = [] {
        didSet { if path.count < oldValue.count { errorMessage = nil } }
    }
    @Published var keyText = "" {
        didSet { if keyText != oldValue { errorMessage = nil } }
    }
    @Published var amount: Decimal = 0 {
        didSet { if amount != oldValue { errorMessage = nil } }
    }
    @Published private(set) var recipient: PixRecipient?
    @Published private(set) var balance: Decimal = 0
    @Published private(set) var receipt: PixReceipt?
    @Published private(set) var isWorking = false
    @Published private(set) var errorMessage: String?

    private let repository: any BankRepository & PixRepository
    private let authenticator: UserAuthenticator

    init(repository: any BankRepository & PixRepository, authenticator: UserAuthenticator) {
        self.repository = repository
        self.authenticator = authenticator
    }

    var canConfirmKey: Bool {
        !keyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isWorking
    }

    var canConfirmAmount: Bool {
        amount > 0 && !isWorking
    }

    func confirmKey() async {
        guard let key = PixKey(keyText) else {
            errorMessage = BankError.invalidPixKey.localizedDescription
            return
        }
        await perform {
            async let recipient = self.repository.findRecipient(key: key)
            async let account = self.repository.fetchAccount()
            let (newRecipient, newAccount) = try await (recipient, account)
            // O campo continua editável durante a busca: a resposta só vale para a chave que está nele.
            guard PixKey(self.keyText) == key else { return }
            self.recipient = newRecipient
            self.balance = newAccount.balance
            self.path = [.amount]
        }
    }

    func confirmAmount() {
        guard amount > 0 else {
            errorMessage = BankError.invalidAmount.localizedDescription
            return
        }
        guard amount <= balance else {
            errorMessage = BankError.insufficientFunds.localizedDescription
            return
        }
        path = [.amount, .review]
    }

    func confirmTransfer() async {
        guard let recipient, receipt == nil else { return }
        // Lido uma vez: o valor enviado é o mesmo que o usuário autenticou.
        let amount = amount
        await perform {
            let value = CurrencyFormatter.string(from: amount)
            try await self.authenticator.authenticate(reason: "Confirme o Pix de \(value) para \(recipient.name).")
            let transaction = try await self.repository.sendPix(to: recipient, amount: amount)
            self.receipt = PixReceipt(transaction: transaction, recipient: recipient)
        }
    }

    /// Uma operação por vez: um toque duplo não envia dois Pix.
    private func perform(_ operation: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            try await operation()
        } catch AuthenticationError.cancelled {
            // Quem cancelou sabe o que fez: basta continuar na revisão.
        } catch is CancellationError {
            // A tarefa foi interrompida: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
