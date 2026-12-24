import Foundation

/// Dados fictícios gravados na primeira abertura do app.
enum SeedData {
    static let account = Account(
        id: UUID(),
        holderName: "Rodrigo Vart",
        agency: "0001",
        number: "123456-7",
        balance: 12_480.90,
        creditLimit: 8_000
    )

    static let cards = [
        BankCard(id: UUID(), type: .physical, lastDigits: "4825", holderName: "RODRIGO VART", invoiceAmount: 1_284.30, availableLimit: 6_715.70, isBlocked: false),
        BankCard(id: UUID(), type: .virtual, lastDigits: "9012", holderName: "RODRIGO VART", invoiceAmount: 0, availableLimit: 8_000, isBlocked: false),
    ]

    static func transactions(now: Date = Date()) -> [Transaction] {
        func make(_ title: String, _ category: String, _ amount: Decimal, _ kind: TransactionKind, hoursAgo: Double) -> Transaction {
            Transaction(id: UUID(), title: title, category: category, amount: amount, kind: kind, date: now.addingTimeInterval(-3600 * hoursAgo))
        }

        return [
            make("Padaria", "Alimentação", 38.40, .expense, hoursAgo: 1),
            make("Assinatura de streaming", "Assinaturas", 54.90, .expense, hoursAgo: 2),
            make("Pix recebido — Ana", "Pix", 250, .income, hoursAgo: 5),
            make("Supermercado", "Mercado", 342.50, .expense, hoursAgo: 24),
            make("Salário — Aurora Tecnologia", "Salário", 7_000, .income, hoursAgo: 48),
            make("Corrida de aplicativo", "Transporte", 27.80, .expense, hoursAgo: 52),
            make("Restaurante", "Alimentação", 96.70, .expense, hoursAgo: 75),
            make("Farmácia", "Saúde", 64.35, .expense, hoursAgo: 121),
            make("Pix enviado — Bruno", "Pix", 120, .expense, hoursAgo: 146),
            make("Conta de luz", "Casa", 187.22, .expense, hoursAgo: 194),
            make("Academia", "Saúde", 109.90, .expense, hoursAgo: 243),
            make("Feira", "Mercado", 83.15, .expense, hoursAgo: 290),
            make("Pix recebido — Carla", "Pix", 75, .income, hoursAgo: 338),
            make("Internet", "Casa", 119.90, .expense, hoursAgo: 410),
        ]
    }
}
