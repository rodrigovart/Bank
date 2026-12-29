import Foundation

/// Dados fictícios gravados na primeira abertura do app.
enum SeedData {
    static let account = Account(
        id: UUID(),
        institution: "Bank",
        holderName: "Rodrigo Vart",
        agency: "0001",
        number: "123456-7",
        balance: 12_480.90,
        creditLimit: 8_000
    )

    /// De outro banco: o Pix sai sempre da conta principal.
    static let secondAccount = Account(
        id: UUID(),
        institution: "Banco Horizonte",
        holderName: "Rodrigo Vart",
        agency: "0420",
        number: "98765-4",
        balance: 2_310.55,
        creditLimit: 0
    )

    static let cards = [
        PaymentCard(id: UUID(), institution: "Bank", type: .physical, lastDigits: "4825", holderName: "RODRIGO VART", invoiceAmount: 1_284.30, availableLimit: 6_715.70, isBlocked: false),
        PaymentCard(id: UUID(), institution: "Bank", type: .virtual, lastDigits: "9012", holderName: "RODRIGO VART", invoiceAmount: 0, availableLimit: 8_000, isBlocked: false),
    ]

    static let bills = [
        bill("Aluguel", .rent, 1_800, dueDay: 5, account.source),
        bill("Academia", .health, 109.90, dueDay: 8, secondAccount.source),
        bill("Conta de luz", .utilities, 187.22, varies: true, dueDay: 10, account.source),
        bill("Internet", .utilities, 119.90, dueDay: 15, secondAccount.source),
        bill("Curso de inglês", .education, 180, dueDay: 22, account.source),
        bill("Assinatura de streaming", .subscriptions, 54.90, dueDay: 28, cards[0].source),
    ]

    private static func bill(
        _ name: String, _ category: TransactionCategory, _ amount: Decimal, varies: Bool = false, dueDay: Int, _ source: TransactionSource
    ) -> RecurringBill {
        RecurringBill(
            id: UUID(), name: name, amount: amount, amountVaries: varies, dueDay: dueDay, category: category, source: source
        )
    }

    /// Como o banco mandaria: sem dizer o que é fatura ou transferência. O app reconhece.
    static func transactions(now: Date = Date()) -> [ImportedTransaction] {
        let main = account.source
        let other = secondAccount.source
        let card = cards[0].source
        func make(_ title: String, _ category: TransactionCategory, _ amount: Decimal, _ kind: TransactionKind, _ source: TransactionSource, installment: Installment? = nil, isPending: Bool = false, hoursAgo: Double) -> ImportedTransaction {
            ImportedTransaction(
                externalID: "exemplo-\(title)-\(Int(hoursAgo))",
                title: title,
                amount: amount,
                kind: kind,
                date: now.addingTimeInterval(-3600 * hoursAgo),
                source: source,
                installment: installment,
                isPending: isPending,
                categoryID: category.id
            )
        }

        // No mesmo dia de três meses seguidos, para o app perguntar se é uma conta fixa.
        let storage = (0..<3).compactMap { months -> ImportedTransaction? in
            let latest = now.addingTimeInterval(-3600 * 80)
            guard let date = Calendar.current.date(byAdding: .month, value: -months, to: latest) else { return nil }
            return make("Armazenamento na nuvem", .subscriptions, 9.90, .expense, card, hoursAgo: now.timeIntervalSince(date) / 3600)
        }

        return storage + [
            make("Padaria", .restaurants, 38.40, .expense, card, isPending: true, hoursAgo: 1),
            make("Assinatura de streaming", .subscriptions, 54.90, .expense, card, hoursAgo: 2),
            make("Pix recebido — Ana", .other, 250, .income, main, hoursAgo: 5),
            make("Supermercado", .groceries, 342.50, .expense, card, hoursAgo: 24),
            make("Salário — Aurora Tecnologia", .other, 7_000, .income, main, hoursAgo: 48),
            make("Corrida de aplicativo", .transport, 27.80, .expense, card, hoursAgo: 52),
            make("Loja de calçados", .clothing, 133.30, .expense, card, installment: Installment(number: 2, total: 3), hoursAgo: 60),
            make("Almoço", .restaurants, 96.70, .expense, card, hoursAgo: 75),
            make("Transferência para o Banco Horizonte", .other, 300, .expense, main, hoursAgo: 96),
            make("Transferência do Bank", .other, 300, .income, other, hoursAgo: 96),
            make("Farmácia", .health, 64.35, .expense, other, hoursAgo: 121),
            make("Pix enviado — Bruno", .other, 120, .expense, main, hoursAgo: 146),
            make("Conta de luz", .utilities, 187.22, .expense, main, hoursAgo: 194),
            make("Pagamento da fatura", .other, 948.60, .expense, main, hoursAgo: 220),
            make("Academia", .health, 109.90, .expense, other, hoursAgo: 243),
            make("Feira", .groceries, 83.15, .expense, other, hoursAgo: 290),
            make("Pix recebido — Carla", .other, 75, .income, main, hoursAgo: 338),
            make("Internet", .utilities, 119.90, .expense, other, hoursAgo: 410),
            // Mais de 31 dias atrás, para sempre haver outro mês no Extrato.
            make("Supermercado", .groceries, 298.70, .expense, card, hoursAgo: 24 * 32),
            make("Salário — Aurora Tecnologia", .other, 7_000, .income, main, hoursAgo: 24 * 33),
            make("Conta de luz", .utilities, 171.05, .expense, main, hoursAgo: 24 * 38),
            make("Loja de calçados", .clothing, 133.30, .expense, card, installment: Installment(number: 1, total: 3), hoursAgo: 24 * 39),
            make("Consulta médica", .health, 220, .expense, other, hoursAgo: 24 * 40),
        ]
    }

    /// Desenha a tela enquanto a de verdade não chega.
    static var placeholders: [Transaction] {
        transactions().map { item in
            let category = TransactionCategory.defaults.first { $0.id == item.categoryID } ?? .other
            return Transaction(
                id: UUID(), title: item.title, category: category, amount: item.amount, kind: item.kind, date: item.date,
                source: item.source
            )
        }
    }
}
