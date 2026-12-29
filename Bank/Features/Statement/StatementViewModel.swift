import Foundation

@MainActor
final class StatementViewModel: ObservableObject {
    @Published private(set) var transactions: [Transaction] = [] {
        didSet { updateInstitutions() }
    }
    /// Os bancos com transações, em ordem alfabética. Fica guardado porque a tela lê várias vezes a cada mudança.
    private(set) var institutions: [String] = []
    @Published var selectedKind: TransactionKind?
    @Published var searchText = ""
    @Published private var chosenInstitution: String?
    /// `nil` acompanha o mês atual, mesmo que ele vire com o app aberto.
    @Published private var chosenMonth: CalendarMonth?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let repository: BankRepository
    private var latestLoad = 0

    init(repository: BankRepository) {
        self.repository = repository
    }

    var month: CalendarMonth {
        chosenMonth ?? CalendarMonth(containing: Date())
    }

    /// Os meses com transações e o atual, do mais novo para o mais antigo.
    var availableMonths: [CalendarMonth] {
        var months: [CalendarMonth] = [CalendarMonth(containing: Date())]
        // Perguntar o mês ao calendário a cada transação pesa em um histórico longo: só quando ele muda.
        for transaction in transactions where !(months.last?.contains(transaction.date) ?? false) {
            months.append(CalendarMonth(containing: transaction.date))
        }
        return Set(months).sorted(by: >)
    }

    func selectMonth(_ month: CalendarMonth) {
        chosenMonth = month == CalendarMonth(containing: Date()) ? nil : month
    }

    /// `nil` mostra todos. Um banco que saiu do app deixa de filtrar: sem o botão dele, não haveria como voltar.
    var institution: String? {
        get { chosenInstitution.flatMap { institutions.contains($0) ? $0 : nil } }
        set { chosenInstitution = newValue }
    }

    private func updateInstitutions() {
        institutions = Set(transactions.compactMap { $0.source?.institution })
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private var institutionTransactions: [Transaction] {
        guard let institution else { return transactions }
        return transactions.filter { $0.source?.institution == institution }
    }

    /// Sem busca, só o mês escolhido. A busca procura em todos.
    var filteredTransactions: [Transaction] {
        let month = month
        return institutionTransactions.filter { transaction in
            guard !searchText.isEmpty || month.contains(transaction.date) else { return false }
            let matchesKind = selectedKind == nil || transaction.kind == selectedKind
            let matchesSearch = searchText.isEmpty ||
                transaction.title.localizedStandardContains(searchText) ||
                transaction.label.localizedStandardContains(searchText) ||
                transaction.source?.name.localizedStandardContains(searchText) == true
            return matchesKind && matchesSearch
        }
    }

    var sections: [StatementSection] {
        StatementSection.group(filteredTransactions)
    }

    /// Considera todas as transações do mês e do banco escolhidos, sem o tipo e a busca da lista.
    var summary: StatementSummary {
        StatementSummary(transactions: institutionTransactions, month: month)
    }

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes { await load() }
    }

    /// Duas cargas podem se cruzar, como "Tentar novamente" e um aviso de mudança: só a mais nova vale.
    func load() async {
        latestLoad += 1
        let current = latestLoad
        isLoading = true
        defer { if current == latestLoad { isLoading = false } }
        do {
            let newTransactions = try await repository.fetchTransactions()
            guard current == latestLoad else { return }
            transactions = newTransactions
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
