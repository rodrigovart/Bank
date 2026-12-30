import Foundation

// As telas tiradas do banco local. Saem junto com o SwiftData, quando todas lerem do servidor.

struct LocalHomeRepository: HomeRepository {
    let bank: any BankRepository
    var now: @Sendable () -> Date = { Date() }

    func fetchHome() async throws -> MonthOverview {
        async let transactions = bank.fetchTransactions()
        async let accounts = bank.fetchAccounts()
        async let cards = bank.fetchCards()
        let month = CalendarMonth(containing: now())
        return try await MonthOverview(
            month: month,
            summary: StatementSummary(transactions: transactions, month: month),
            banks: BanksOverview(accounts: accounts, cards: cards)
        )
    }

    func changes() -> AsyncStream<Void> { bank.changes() }
}

extension BanksOverview {
    init(accounts: [Account], cards: [PaymentCard]) {
        self.init(
            total: accounts.reduce(0) { $0 + $1.balance },
            accounts: accounts.map {
                AccountBalance(id: $0.id, bank: $0.institution, name: "Conta \($0.number)", amount: $0.balance)
            },
            invoices: cards.filter { $0.invoiceAmount > 0 }.map {
                CardInvoice(id: $0.id, bank: $0.institution, cardName: "Final \($0.lastDigits)", amount: $0.invoiceAmount)
            }
        )
    }
}

struct LocalBanksRepository: BanksRepository {
    let bank: any BankRepository
    var now: @Sendable () -> Date = { Date() }

    func fetchBanks() async throws -> ConnectedBanks {
        async let accounts = bank.fetchAccounts()
        async let cards = bank.fetchCards()
        return ConnectedBanks(accounts: try await accounts, cards: try await cards, now: now())
    }

    func changes() -> AsyncStream<Void> { bank.changes() }
}

extension ConnectedBanks {
    init(accounts: [Account], cards: [PaymentCard], now: Date) {
        let overview = BanksOverview(accounts: accounts, cards: cards)
        var names: [String] = []
        for name in accounts.map(\.institution) + cards.map(\.institution) where !names.contains(name) { names.append(name) }
        self.init(total: overview.total, banks: names.map { name in
            ConnectedBank(
                id: name, name: name, updatedAt: now,
                accounts: overview.accounts.filter { $0.bank == name },
                cards: cards.filter { $0.institution == name }.map { card in
                    CardStatus(
                        id: card.id, name: "Cartão final \(card.lastDigits)", limit: card.totalLimit, usedLimit: card.invoiceAmount,
                        invoice: overview.invoices.first { $0.id == card.id }
                    )
                }
            )
        })
    }
}

struct LocalYearRepository: YearRepository {
    let bank: any BankRepository
    var now: @Sendable () -> Date = { Date() }

    func fetchYear() async throws -> YearOverview {
        YearOverview(transactions: try await bank.fetchTransactions(), now: now())
    }

    func changes() -> AsyncStream<Void> { bank.changes() }
}

struct LocalBudgetRepository: BudgetRepository {
    let bank: any BankRepository
    let categories: any CategoryRepository
    let bills: any BillRepository
    var now: @Sendable () -> Date = { Date() }

    func fetchBudget() async throws -> MonthBudget {
        MonthBudget(categories: try await fetchCategories(), now: now())
    }

    func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail {
        guard let detail = try await fetchCategories().first(where: { $0.line.id == id }) else { throw BankError.categoryNotFound }
        return detail
    }

    func changes() -> AsyncStream<Void> { bank.changes() }

    private func fetchCategories() async throws -> [CategoryBudgetDetail] {
        async let categories = categories.fetchCategories()
        async let transactions = bank.fetchTransactions()
        async let bills = bills.fetchBillsOverview()
        return try await CategoryBudgetDetail.all(
            categories: categories, transactions: transactions, bills: bills.bills
        )
    }
}

// Os dados de exemplo inteiros em um objeto só, como o `BFFRepository`.
extension SwiftDataBankRepository: HomeRepository, StatementRepository, BanksRepository, YearRepository, BudgetRepository {
    nonisolated func fetchHome() async throws -> MonthOverview { try await LocalHomeRepository(bank: self).fetchHome() }

    nonisolated func fetchStatement(of month: CalendarMonth) async throws -> MonthStatement {
        try await LocalStatementRepository(bank: self).fetchStatement(of: month)
    }

    nonisolated func searchTransactions(_ text: String) async throws -> StatementSearch {
        try await LocalStatementRepository(bank: self).searchTransactions(text)
    }

    nonisolated func fetchBanks() async throws -> ConnectedBanks { try await LocalBanksRepository(bank: self).fetchBanks() }

    nonisolated func fetchYear() async throws -> YearOverview { try await LocalYearRepository(bank: self).fetchYear() }

    nonisolated func fetchBudget() async throws -> MonthBudget { try await budget.fetchBudget() }

    nonisolated func fetchCategoryBudget(id: String) async throws -> CategoryBudgetDetail {
        try await budget.fetchCategoryBudget(id: id)
    }

    private nonisolated var budget: LocalBudgetRepository { LocalBudgetRepository(bank: self, categories: self, bills: self) }
}
