import Foundation

/// As contas fixas do mês atual: o que falta pagar e o que já foi pago.
@MainActor
final class BillsViewModel: ObservableObject {
    @Published private(set) var bills: MonthBills?
    @Published private(set) var suggestion: BillSuggestion?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isWorking = false

    private let bank: BankRepository
    private let repository: BillRepository
    private let now: () -> Date
    private var latestLoad = 0

    init(bank: BankRepository, repository: BillRepository, now: @escaping () -> Date = Date.init) {
        self.bank = bank
        self.repository = repository
        self.now = now
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// Com o app aberto, uma conta vence e o mês vira sem nenhum dado mudar.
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
            async let bills = repository.fetchBills()
            async let transactions = bank.fetchTransactions()
            async let suggestion = repository.fetchBillSuggestion()
            let (newBills, newTransactions, newSuggestion) = try await (bills, transactions, suggestion)
            guard current == latestLoad else { return }
            self.bills = MonthBills(
                bills: newBills, transactions: newTransactions, month: CalendarMonth(containing: now())
            )
            self.suggestion = newSuggestion
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }

    func dueStatus(of item: MonthBill) -> BillDueStatus {
        BillDueStatus(dueDate: item.dueDate, now: now())
    }

    /// Devolve a mensagem de erro, ou `nil` quando deu certo. A lista muda pelo aviso do repositório.
    func setPaid(_ isPaid: Bool, _ item: MonthBill) async -> String? {
        await perform { try await repository.setBill(id: item.id, isPaid: isPaid) }
    }

    func acceptSuggestion() async -> String? {
        guard let bill = suggestion?.bill else { return nil }
        return await perform { try await repository.addBill(bill) }
    }

    func declineSuggestion() async -> String? {
        guard let bill = suggestion?.bill else { return nil }
        return await perform { try await repository.dismissBillSuggestion(name: bill.name) }
    }

    /// Uma ação por vez: o segundo toque de um toque duplo não faz nada.
    private func perform(_ action: () async throws -> Void) async -> String? {
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        do {
            try await action()
            return nil
        } catch is CancellationError {
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

/// Quanto falta para uma conta vencer.
enum BillDueStatus: Equatable {
    /// `later`: ainda longe, basta o dia.
    case overdue, today, soon(days: Int), later

    private static let soonDays = 3

    init(dueDate: Date, now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: dueDate)).day ?? 0
        self = switch days {
        case ..<0: .overdue
        case 0: .today
        case ...Self.soonDays: .soon(days: days)
        default: .later
        }
    }
}
