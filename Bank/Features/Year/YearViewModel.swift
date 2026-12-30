import Foundation

/// Os últimos 12 meses, e qual mês e categoria a pessoa está olhando.
@MainActor
final class YearViewModel: ObservableObject {
    @Published private(set) var overview: YearOverview?
    @Published private(set) var errorMessage: String?
    @Published private var chosenCategoryID: String?
    /// `nil` acompanha o mês atual, mesmo que ele vire com o app aberto.
    @Published private var chosenMonth: CalendarMonth?

    private let repository: BankRepository
    private let now: () -> Date
    private var latestLoad = 0

    init(repository: BankRepository, now: @escaping () -> Date = Date.init) {
        self.repository = repository
        self.now = now
    }

    /// `nil` mostra todas. Uma categoria que ficou sem gasto deixa de filtrar: sem o botão dela, não haveria como voltar.
    var categoryID: String? {
        get { category?.id }
        set { chosenCategoryID = newValue }
    }

    var category: TransactionCategory? {
        overview?.categories.first { $0.id == chosenCategoryID }
    }

    /// O mês escolhido ou, se ele já saiu dos 12, o atual.
    var selected: StatementSummary? {
        overview?.months.first { $0.month == chosenMonth } ?? overview?.months.last
    }

    var isCurrentMonthSelected: Bool { selected?.month == overview?.months.last?.month }

    func selectMonth(_ month: CalendarMonth) {
        chosenMonth = month == overview?.months.last?.month ? nil : month
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// O mês pode virar com o app aberto, sem nenhum dado mudar.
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
            let transactions = try await repository.fetchTransactions()
            guard current == latestLoad else { return }
            overview = YearOverview(transactions: transactions, now: now())
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
