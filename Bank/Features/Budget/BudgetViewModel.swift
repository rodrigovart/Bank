import Foundation

/// O orçamento do mês atual, por categoria.
@MainActor
final class BudgetViewModel: ObservableObject {
    @Published private(set) var budget: MonthBudget?
    @Published private(set) var errorMessage: String?

    private let bank: BankRepository
    private let categories: CategoryRepository
    private let bills: BillRepository
    private let now: () -> Date
    private var latestLoad = 0

    init(
        bank: BankRepository, categories: CategoryRepository, bills: BillRepository, now: @escaping () -> Date = Date.init
    ) {
        self.bank = bank
        self.categories = categories
        self.bills = bills
        self.now = now
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = bank.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// O valor por dia muda à meia-noite, sem nenhum dado mudar.
    func observeDays() async {
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in }) {
            await load()
        }
    }

    /// Duas cargas podem se cruzar, como "Tentar novamente" e um aviso de mudança: só a mais nova vale.
    func load() async {
        latestLoad += 1
        let current = latestLoad
        do {
            async let categories = categories.fetchCategories()
            async let transactions = bank.fetchTransactions()
            async let bills = bills.fetchBills()
            let (newCategories, newTransactions, newBills) = try await (categories, transactions, bills)
            guard current == latestLoad else { return }
            let now = now()
            budget = MonthBudget(
                categories: newCategories,
                transactions: newTransactions,
                bills: MonthBills(bills: newBills, transactions: newTransactions, month: CalendarMonth(containing: now)),
                now: now
            )
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
