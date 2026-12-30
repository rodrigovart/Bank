import BankCore
import Foundation

enum NewTransactionResult: Equatable {
    /// `invalid`: o que falta está escrito embaixo de cada campo.
    case saved, invalid, failed(String)
}

/// Lança à mão o que nenhum banco traz.
@MainActor
final class NewTransactionViewModel: ObservableObject {
    /// Dois meses: dá para completar o mês passado sem ir longe demais por engano.
    static let days = -60...0

    @Published private(set) var options: NewTransactionOptions?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isSaving = false
    @Published private(set) var amountError: String?
    @Published private(set) var titleError: String?

    @Published var kind = TransactionKind.expense
    @Published var amount: Decimal = 0 { didSet { amountError = nil } }
    @Published var title = "" { didSet { titleError = nil } }
    /// Zero é hoje, e -1 é ontem.
    @Published var dayOffset = 0
    @Published var repeatsMonthly = false
    @Published private var chosenCategoryID: String?
    @Published private var chosenSourceID: UUID?

    /// O mesmo até dar certo: se a conexão cair no meio, tentar de novo não lança duas vezes.
    private var id = UUID()
    private let repository: NewTransactionRepository
    private let now: () -> Date

    init(repository: NewTransactionRepository, now: @escaping () -> Date = Date.init) {
        self.repository = repository
        self.now = now
    }

    /// Enquanto a pessoa não escolhe, vale a categoria que ela mandou usar sempre no lugar com este nome.
    var categoryID: String {
        get {
            chosenCategoryID ?? options?.categoryIDsByPlace[TransactionPlace.key(for: title)] ?? TransactionCategory.other.id
        }
        set { chosenCategoryID = newValue }
    }

    var sources: [TransactionSource] {
        (options?.sources ?? []).filter { $0.accepts(kind) }
    }

    /// Uma escolha que saiu da lista, como o cartão ao trocar para entrada, volta para a primeira opção.
    var sourceID: UUID {
        get { (sources.first { $0.id == chosenSourceID } ?? sources.first ?? .cash).id }
        set { chosenSourceID = newValue }
    }

    var date: Date {
        let now = now()
        return Calendar.current.date(byAdding: .day, value: dayOffset, to: now) ?? now
    }

    var dayTitle: String { date.dayTitle(now: now()) }

    func load() async {
        guard options == nil else { return }
        do {
            options = try await repository.fetchNewTransactionOptions()
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Devolve `nil` quando não há o que contar: já havia uma gravação em andamento ou ela foi cancelada.
    func save() async -> NewTransactionResult? {
        guard !isSaving else { return nil }
        guard isValid() else { return .invalid }
        isSaving = true
        defer { isSaving = false }
        let new = NewTransaction(
            id: id, title: title, amount: amount, kind: kind, categoryID: categoryID, sourceID: sourceID, date: date,
            // Escondido em uma entrada, não vale.
            repeatsMonthly: kind == .expense && repeatsMonthly
        )
        do {
            try await repository.addTransaction(new)
            id = UUID()
            return .saved
        } catch is CancellationError {
            return nil
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Confere os dois campos de uma vez, para a pessoa não descobrir um erro por toque.
    private func isValid() -> Bool {
        amountError = amount > 0 ? nil : BankError.invalidAmount.localizedDescription
        do {
            _ = try NewTransaction.validTitle(title)
            titleError = nil
        } catch {
            titleError = error.localizedDescription
        }
        return amountError == nil && titleError == nil
    }
}
