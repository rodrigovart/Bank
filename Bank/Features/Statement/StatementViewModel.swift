import BankCore
import Foundation

/// Um mês do Extrato por vez. A busca procura em todos.
@MainActor
final class StatementViewModel: ObservableObject {
    /// `nil` enquanto o mês escolhido não chegou.
    @Published private(set) var statement: MonthStatement? { didSet { updateInstitutions() } }
    /// `nil` sem busca, ou enquanto a primeira resposta não chegou. A anterior fica na tela até a próxima.
    @Published private(set) var results: StatementSearch? { didSet { updateInstitutions() } }
    /// Os bancos com transações, em ordem alfabética. Fica guardado porque a tela lê várias vezes a cada mudança.
    private(set) var institutions: [String] = []
    @Published var selectedKind: TransactionKind?
    @Published var searchText = ""
    @Published private var chosenInstitution: String?
    /// `nil` acompanha o mês atual, mesmo que ele vire com o app aberto.
    @Published private var chosenMonth: CalendarMonth?
    @Published private(set) var errorMessage: String?
    @Published private(set) var searchErrorMessage: String?

    private let repository: any StatementRepository
    /// Quanto esperar a pessoa parar de digitar: sem isto, cada letra seria uma chamada.
    private let typingPause: Duration
    private var months: [CalendarMonth] = []
    private var latestLoad = 0
    private var latestSearch = 0
    /// O texto que trouxe `results`.
    private var foundQuery: String?

    init(repository: any StatementRepository, typingPause: Duration = .milliseconds(300)) {
        self.repository = repository
        self.typingPause = typingPause
    }

    // MARK: - Mês

    var month: CalendarMonth { statement?.month ?? requestedMonth }

    private var requestedMonth: CalendarMonth { chosenMonth ?? CalendarMonth(containing: Date()) }

    /// Os meses com transações e o atual, do mais novo para o mais antigo.
    var availableMonths: [CalendarMonth] {
        Set(months + [CalendarMonth(containing: Date()), month]).sorted(by: >)
    }

    func selectMonth(_ month: CalendarMonth) async {
        guard month != self.month || statement == nil else { return }
        chosenMonth = month == CalendarMonth(containing: Date()) ? nil : month
        statement = nil
        errorMessage = nil
        await load()
    }

    // MARK: - Filtros

    /// `nil` mostra todos. Um banco que não aparece mais deixa de filtrar: sem o botão dele, não haveria como voltar.
    var institution: String? {
        get { chosenInstitution.flatMap { institutions.contains($0) ? $0 : nil } }
        set { chosenInstitution = newValue }
    }

    private func updateInstitutions() {
        institutions = Set(((statement?.transactions ?? []) + (results?.transactions ?? [])).compactMap { $0.source?.institution })
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func inInstitution(_ transactions: [Transaction]) -> [Transaction] {
        guard let institution else { return transactions }
        return transactions.filter { $0.source?.institution == institution }
    }

    var filteredTransactions: [Transaction] {
        let transactions = isSearching ? results?.transactions : statement?.transactions
        return inInstitution(transactions ?? []).filter { selectedKind == nil || $0.kind == selectedKind }
    }

    var sections: [StatementSection] {
        StatementSection.group(filteredTransactions)
    }

    /// Considera todas as transações do mês e do banco escolhidos, sem o tipo e a busca da lista.
    var summary: StatementSummary {
        StatementSummary(transactions: inInstitution(statement?.transactions ?? []), month: month)
    }

    // MARK: - Busca

    var isSearching: Bool { !query.isEmpty }

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Chamada a cada mudança do texto. A tela cancela a anterior.
    func search() async {
        guard isSearching else {
            latestSearch += 1
            results = nil
            searchErrorMessage = nil
            return
        }
        guard (try? await Task.sleep(for: typingPause)) != nil else { return }
        await findTransactions()
    }

    func findTransactions() async {
        latestSearch += 1
        let current = latestSearch
        let query = query
        do {
            let found = try await repository.searchTransactions(query)
            guard current == latestSearch else { return }
            results = found
            foundQuery = query
            searchErrorMessage = nil
        } catch is CancellationError {
            // A pessoa continuou digitando ou saiu da tela: não há erro para mostrar.
        } catch {
            guard current == latestSearch else { return }
            // Ao ler de novo a mesma busca, o que já está na tela continua valendo. O de outro texto enganaria.
            if foundQuery != query { results = nil }
            searchErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Leitura

    /// Carrega e continua atualizando enquanto a tela estiver visível.
    func observe() async {
        let changes = repository.changes()
        await load()
        for await _ in changes {
            await load()
            if isSearching { await findTransactions() }
        }
    }

    /// Duas cargas podem se cruzar, como a de um mês e a do seguinte: só a mais nova vale.
    func load() async {
        latestLoad += 1
        let current = latestLoad
        do {
            let newStatement = try await repository.fetchStatement(of: requestedMonth)
            guard current == latestLoad else { return }
            statement = newStatement
            months = newStatement.months
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            guard current == latestLoad else { return }
            errorMessage = error.localizedDescription
        }
    }
}
