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
        PaymentCard(id: UUID(), type: .physical, lastDigits: "4825", holderName: "RODRIGO VART", invoiceAmount: 1_284.30, availableLimit: 6_715.70, isBlocked: false),
        PaymentCard(id: UUID(), type: .virtual, lastDigits: "9012", holderName: "RODRIGO VART", invoiceAmount: 0, availableLimit: 8_000, isBlocked: false),
    ]

    static func transactions(now: Date = Date()) -> [Transaction] {
        func make(_ title: String, _ category: TransactionCategory, _ amount: Decimal, _ kind: TransactionKind, hoursAgo: Double) -> Transaction {
            Transaction(id: UUID(), title: title, category: category, amount: amount, kind: kind, date: now.addingTimeInterval(-3600 * hoursAgo))
        }

        return [
            make("Padaria", .food, 38.40, .expense, hoursAgo: 1),
            make("Assinatura de streaming", .subscriptions, 54.90, .expense, hoursAgo: 2),
            make("Pix recebido — Ana", .pix, 250, .income, hoursAgo: 5),
            make("Supermercado", .groceries, 342.50, .expense, hoursAgo: 24),
            make("Salário — Aurora Tecnologia", .salary, 7_000, .income, hoursAgo: 48),
            make("Corrida de aplicativo", .transport, 27.80, .expense, hoursAgo: 52),
            make("Restaurante", .food, 96.70, .expense, hoursAgo: 75),
            make("Farmácia", .health, 64.35, .expense, hoursAgo: 121),
            make("Pix enviado — Bruno", .pix, 120, .expense, hoursAgo: 146),
            make("Conta de luz", .home, 187.22, .expense, hoursAgo: 194),
            make("Academia", .health, 109.90, .expense, hoursAgo: 243),
            make("Feira", .groceries, 83.15, .expense, hoursAgo: 290),
            make("Pix recebido — Carla", .pix, 75, .income, hoursAgo: 338),
            make("Internet", .home, 119.90, .expense, hoursAgo: 410),
            // Mais de 31 dias atrás, para sempre haver outro mês no Extrato.
            make("Supermercado", .groceries, 298.70, .expense, hoursAgo: 24 * 32),
            make("Salário — Aurora Tecnologia", .salary, 7_000, .income, hoursAgo: 24 * 33),
            make("Conta de luz", .home, 171.05, .expense, hoursAgo: 24 * 38),
            make("Consulta médica", .health, 220, .expense, hoursAgo: 24 * 40),
        ]
    }
}
