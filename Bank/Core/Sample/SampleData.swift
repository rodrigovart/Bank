import BankCore
import Foundation

/// Dados fictícios, só na memória: para conhecer o app sem um servidor, e para os testes de interface.
struct SampleData {
    var categories = TransactionCategory.defaults
    var transactions: [Transaction]
    var bills: [RecurringBill]
    /// "Usar sempre neste lugar": a categoria por `TransactionPlace.key(for:)`.
    var categoryIDsByPlace: [String: String] = [:]
    /// Os lançamentos que o app criou ao marcar uma conta fixa como paga.
    var billEntries: Set<UUID> = []
    /// `nil` depois que a pessoa responde.
    var suggestion: BillSuggestion?

    init(now: Date = Date()) {
        transactions = (Self.latest(now: now) + Self.olderMonths(now: now)).sorted { $0.date > $1.date }
        bills = Self.defaultBills
        suggestion = transactions.first { $0.title == Self.repeatedTitle }.map { latest in
            BillSuggestion(monthCount: Self.repeatedMonths, bill: RecurringBill(
                id: UUID(), name: latest.title, amount: latest.amount, amountVaries: false,
                dueDay: Calendar.current.component(.day, from: latest.date), category: latest.category, source: latest.source
            ))
        }
    }
}

// MARK: - Bancos

extension SampleData {
    static let account = TransactionSource(id: UUID(), kind: .account, institution: "Bank")
    /// De outro banco.
    static let secondAccount = TransactionSource(id: UUID(), kind: .account, institution: "Banco Horizonte")
    static let card = TransactionSource(id: UUID(), kind: .card, institution: "Bank")
    /// O dinheiro vivo vem primeiro: é para ele que o lançamento à mão mais serve.
    static let sources = [TransactionSource.cash, account, secondAccount, card]

    static func banks(now: Date = Date()) -> ConnectedBanks {
        let invoice = CardInvoice(id: card.id, bank: card.institution, cardName: "Final 4825", amount: 1_284.30)
        let banks = [
            ConnectedBank(
                id: account.institution, name: account.institution, updatedAt: now,
                accounts: [AccountBalance(id: account.id, bank: account.institution, name: "Conta 123456-7", amount: 12_480.90)],
                cards: [
                    CardStatus(id: card.id, name: "Cartão final 4825", limit: 8_000, usedLimit: invoice.amount, invoice: invoice),
                    CardStatus(id: virtualCardID, name: "Cartão final 9012", limit: 8_000, usedLimit: 0),
                ]
            ),
            ConnectedBank(
                id: secondAccount.institution, name: secondAccount.institution, updatedAt: now,
                accounts: [
                    AccountBalance(id: secondAccount.id, bank: secondAccount.institution, name: "Conta 98765-4", amount: 2_310.55),
                ],
                cards: []
            ),
        ]
        return ConnectedBanks(total: banks.flatMap(\.accounts).reduce(0) { $0 + $1.amount }, banks: banks)
    }

    private static let virtualCardID = UUID()
}

// MARK: - Contas fixas

extension SampleData {
    private static let defaultBills = [
        bill("Aluguel", .rent, 1_800, dueDay: 5, account),
        bill("Academia", .health, 109.90, dueDay: 8, secondAccount),
        bill("Conta de luz", .utilities, 187.22, varies: true, dueDay: 10, account),
        bill("Internet", .utilities, 119.90, dueDay: 15, secondAccount),
        bill("Curso de inglês", .education, 180, dueDay: 22, account),
        bill("Assinatura de streaming", .subscriptions, 54.90, dueDay: 28, card),
    ]

    private static func bill(
        _ name: String, _ category: TransactionCategory, _ amount: Decimal, varies: Bool = false, dueDay: Int, _ source: TransactionSource
    ) -> RecurringBill {
        RecurringBill(
            id: UUID(), name: name, amount: amount, amountVaries: varies, dueDay: dueDay, category: category, source: source
        )
    }
}

// MARK: - Lançamentos

extension SampleData {
    /// O gasto que o app sugere como conta fixa.
    private static let repeatedTitle = "Armazenamento na nuvem"
    private static let repeatedMonths = 3

    private static func latest(now: Date) -> [Transaction] {
        func make(
            _ title: String, _ category: TransactionCategory, _ amount: Decimal, _ kind: TransactionKind = .expense,
            from source: TransactionSource, purpose: TransactionPurpose = .regular, installment: Installment? = nil,
            isPending: Bool = false, hoursAgo: Double
        ) -> Transaction {
            Transaction(
                id: UUID(), title: title, category: category, amount: amount, kind: kind,
                date: now.addingTimeInterval(-3600 * hoursAgo), source: source, purpose: purpose, installment: installment,
                isPending: isPending
            )
        }

        let repeated = (0..<repeatedMonths).compactMap { months -> Transaction? in
            let latest = now.addingTimeInterval(-3600 * 80)
            guard let date = Calendar.current.date(byAdding: .month, value: -months, to: latest) else { return nil }
            return make(repeatedTitle, .subscriptions, 9.90, from: card, hoursAgo: now.timeIntervalSince(date) / 3600)
        }

        return repeated + [
            make("Padaria", .restaurants, 38.40, from: card, isPending: true, hoursAgo: 1),
            make("Assinatura de streaming", .subscriptions, 54.90, from: card, hoursAgo: 2),
            make("Pix recebido — Ana", .other, 250, .income, from: account, hoursAgo: 5),
            make("Supermercado", .groceries, 342.50, from: card, hoursAgo: 24),
            make("Salário — Aurora Tecnologia", .other, 7_000, .income, from: account, hoursAgo: 48),
            make("Corrida de aplicativo", .transport, 27.80, from: card, hoursAgo: 52),
            make("Loja de calçados", .clothing, 133.30, from: card, installment: Installment(number: 2, total: 3), hoursAgo: 60),
            make("Almoço", .restaurants, 96.70, from: card, hoursAgo: 75),
            make("Transferência para o Banco Horizonte", .other, 300, from: account, purpose: .ownTransfer, hoursAgo: 96),
            make("Transferência do Bank", .other, 300, .income, from: secondAccount, purpose: .ownTransfer, hoursAgo: 96),
            make("Farmácia", .health, 64.35, from: secondAccount, hoursAgo: 121),
            make("Pix enviado — Bruno", .other, 120, from: account, hoursAgo: 146),
            make("Conta de luz", .utilities, 187.22, from: account, hoursAgo: 194),
            make("Pagamento da fatura", .other, 948.60, from: account, purpose: .cardBill, hoursAgo: 220),
            make("Academia", .health, 109.90, from: secondAccount, hoursAgo: 243),
            make("Feira", .groceries, 83.15, from: secondAccount, hoursAgo: 290),
            make("Pix recebido — Carla", .other, 75, .income, from: account, hoursAgo: 338),
            make("Internet", .utilities, 119.90, from: secondAccount, hoursAgo: 410),
            // Mais de 31 dias atrás, para sempre haver outro mês no Extrato.
            make("Supermercado", .groceries, 298.70, from: card, hoursAgo: 24 * 32),
            make("Salário — Aurora Tecnologia", .other, 7_000, .income, from: account, hoursAgo: 24 * 33),
            make("Aluguel", .rent, 1_800, from: account, hoursAgo: 24 * 35),
            make("Conta de luz", .utilities, 171.05, from: account, hoursAgo: 24 * 38),
            make("Loja de calçados", .clothing, 133.30, from: card, installment: Installment(number: 1, total: 3), hoursAgo: 24 * 39),
            make("Consulta médica", .health, 220, from: secondAccount, hoursAgo: 24 * 40),
        ]
    }

    /// Completa os últimos 12 meses, para o panorama do ano. Vem antes dos lançamentos acima, que vão até 40 dias atrás.
    private static func olderMonths(now: Date) -> [Transaction] {
        // Um gasto diferente em cada mês, para as colunas não ficarem iguais.
        let extras: [(String, TransactionCategory, Decimal)] = [
            ("Passagem de ônibus", .transport, 286.40), ("Fone de ouvido", .electronics, 539.40), ("Show", .entertainment, 320),
            ("Casaco", .clothing, 389.90), ("Presente de aniversário", .gifts, 214.50), ("Dentista", .health, 450),
            ("Livros", .education, 162.30), ("Jogo de panelas", .supplies, 418), ("Viagem de feriado", .entertainment, 1_240),
            ("Tênis de corrida", .clothing, 459.90),
        ]
        guard let elevenMonthsAgo = Calendar.current.date(byAdding: .month, value: -11, to: now) else { return [] }
        var month = CalendarMonth(containing: now.addingTimeInterval(-86_400 * 40)).previous
        var transactions: [Transaction] = []
        for (index, extra) in extras.enumerated() where month.end > elevenMonthsAgo {
            func add(
                _ title: String, _ category: TransactionCategory, _ amount: Decimal, _ kind: TransactionKind = .expense,
                from source: TransactionSource, day: Int
            ) {
                transactions.append(Transaction(
                    id: UUID(), title: title, category: category, amount: amount, kind: kind,
                    date: month.date(ofDay: day).addingTimeInterval(3600 * 12), source: source
                ))
            }
            let step = Decimal(index)
            add("Aluguel", .rent, 1_800, from: account, day: 5)
            add("Salário — Aurora Tecnologia", .other, 7_000, .income, from: account, day: 6)
            add("Conta de luz", .utilities, 164.20 + step * 4, from: account, day: 10)
            add("Supermercado", .groceries, 412.30 + step * 9, from: card, day: 8)
            add("Supermercado", .groceries, 268.75 - step * 6, from: card, day: 21)
            add("Almoço", .restaurants, 58.90 + step * 5, from: card, day: 12)
            add("Almoço", .restaurants, 74.50, from: secondAccount, day: 19)
            add(extra.0, extra.1, extra.2, from: card, day: 24)
            month = month.previous
        }
        return transactions
    }
}
