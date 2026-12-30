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
        async let bills = bills.fetchBills()
        let month = CalendarMonth(containing: now())
        return try await CategoryBudgetDetail.all(
            categories: categories, transactions: transactions,
            bills: MonthBills(bills: bills, transactions: transactions, month: month)
        )
    }
}
