import Foundation

enum CategoryEditResult: Equatable {
    case saved, deleted, failed(String)
}

/// O que a pessoa precisa saber antes de apagar uma categoria.
struct CategoryDeletion: Equatable {
    let transactionCount: Int
    /// Para onde as transações podem ir.
    let destinations: [TransactionCategory]
}

/// Cria uma categoria ou edita uma que já existe.
@MainActor
final class CategoryEditorViewModel: ObservableObject {
    @Published var name: String { didSet { nameError = nil } }
    @Published var symbol: CategorySymbol
    /// Zero é o mesmo que não ter limite.
    @Published var monthlyLimit: Decimal
    @Published private(set) var nameError: String?
    @Published private(set) var isWorking = false
    @Published private(set) var deletion: CategoryDeletion?

    let isNew: Bool
    private let id: String
    private let repository: CategoryRepository

    /// - Parameter category: a categoria para editar, ou `nil` para criar uma.
    init(category: TransactionCategory?, repository: CategoryRepository) {
        isNew = category == nil
        id = category?.id ?? UUID().uuidString
        name = category?.name ?? ""
        symbol = category?.symbol ?? .pets
        monthlyLimit = category?.monthlyLimit ?? 0
        self.repository = repository
    }

    /// A categoria de reserva não sai: é para ela que vai o que ainda não tem lugar.
    var isRequired: Bool { id == TransactionCategory.other.id }

    /// Devolve `nil` quando não há o que contar: já havia uma ação em andamento, ela foi cancelada
    /// ou o erro é do nome e aparece no próprio campo.
    func save() async -> CategoryEditResult? {
        await perform {
            let category = TransactionCategory(
                id: id,
                name: name,
                symbol: symbol,
                monthlyLimit: monthlyLimit > 0 ? monthlyLimit : nil
            )
            if isNew {
                try await repository.addCategory(category)
            } else {
                try await repository.updateCategory(category)
            }
            return .saved
        }
    }

    /// Busca o que mostrar na confirmação. O resultado fica em `deletion`.
    func prepareDeletion() async -> CategoryEditResult? {
        await perform {
            let count = try await repository.transactionCount(inCategory: id)
            let destinations = try await repository.fetchCategories().filter { $0.id != id }
            deletion = CategoryDeletion(transactionCount: count, destinations: destinations)
            return nil
        }
    }

    func cancelDeletion() {
        deletion = nil
    }

    /// Sem escolha, vale a categoria de reserva: um lançamento pode ter entrado depois da pergunta.
    func delete(movingTransactionsTo destinationID: String = TransactionCategory.other.id) async -> CategoryEditResult? {
        deletion = nil
        return await perform {
            try await repository.deleteCategory(id: id, movingTransactionsTo: destinationID)
            return .deleted
        }
    }

    /// Uma ação por vez: o segundo toque de um toque duplo não faz nada.
    private func perform(_ action: () async throws -> CategoryEditResult?) async -> CategoryEditResult? {
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        do {
            return try await action()
        } catch let error as BankError where [.emptyCategoryName, .longCategoryName, .duplicateCategoryName].contains(error) {
            nameError = error.localizedDescription
            return nil
        } catch is CancellationError {
            return nil
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
