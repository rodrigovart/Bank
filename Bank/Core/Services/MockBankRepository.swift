import Foundation

enum BankError: LocalizedError {
    case insufficientFunds
    case invalidPixKey
    case invalidAmount

    var errorDescription: String? {
        switch self {
        case .insufficientFunds: return "Saldo insuficiente para essa transferência."
        case .invalidPixKey: return "Chave Pix inválida. Use um CPF, e-mail, telefone ou chave aleatória."
        case .invalidAmount: return "Informe um valor maior que zero."
        }
    }
}

/// Implementação local com dados simulados e latência artificial,
/// para exercitar `async/await` e os estados de loading/erro na UI.
final class MockBankRepository: BankRepository {
    private var account = Account(
        id: UUID(),
        holderName: "Rodrigo Vart",
        agency: "0001",
        number: "123456-7",
        balance: 12_480.90,
        creditLimit: 8_000
    )

    private var transactions: [Transaction] = [
        Transaction(id: UUID(), title: "Salário — Foursys", category: "Salário", amount: 7_000, kind: .income, date: Date().addingTimeInterval(-86400 * 2)),
        Transaction(id: UUID(), title: "Supermercado", category: "Mercado", amount: 342.50, kind: .expense, date: Date().addingTimeInterval(-86400)),
        Transaction(id: UUID(), title: "Pix recebido — Ana", category: "Pix", amount: 250, kind: .income, date: Date().addingTimeInterval(-3600 * 5)),
        Transaction(id: UUID(), title: "Assinatura de streaming", category: "Assinaturas", amount: 54.90, kind: .expense, date: Date().addingTimeInterval(-3600 * 2)),
        Transaction(id: UUID(), title: "Padaria", category: "Alimentação", amount: 38.40, kind: .expense, date: Date().addingTimeInterval(-3600)),
    ]

    private func simulateLatency() async throws {
        try await Task.sleep(nanoseconds: 400_000_000)
    }

    func fetchAccount() async throws -> Account {
        try await simulateLatency()
        return account
    }

    func fetchTransactions() async throws -> [Transaction] {
        try await simulateLatency()
        return transactions.sorted { $0.date > $1.date }
    }

    func fetchCards() async throws -> [BankCard] {
        try await simulateLatency()
        return [
            BankCard(id: UUID(), type: .physical, lastDigits: "4825", holderName: "RODRIGO VART", invoiceAmount: 1_284.30, availableLimit: 6_715.70, isBlocked: false),
            BankCard(id: UUID(), type: .virtual, lastDigits: "9012", holderName: "RODRIGO VART", invoiceAmount: 0, availableLimit: 8_000, isBlocked: false),
        ]
    }

    func sendPix(key: String, amount: Decimal) async throws -> Transaction {
        try await simulateLatency()
        guard PixValidator.isValid(key: key) else { throw BankError.invalidPixKey }
        guard amount > 0 else { throw BankError.invalidAmount }
        guard amount <= account.balance else { throw BankError.insufficientFunds }

        account.balance -= amount
        let transaction = Transaction(
            id: UUID(),
            title: "Pix enviado — \(key)",
            category: "Pix",
            amount: amount,
            kind: .expense,
            date: Date()
        )
        transactions.insert(transaction, at: 0)
        return transaction
    }
}
