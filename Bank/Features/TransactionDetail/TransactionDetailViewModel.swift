import BankCore
import Foundation

enum TransactionEditResult: Equatable {
    case saved, deleted, failed(String)
}

/// Mostra um lançamento e corrige o que o app deduziu dele: a categoria e se entra nas somas.
/// O que a pessoa lançou à mão também pode ser apagado.
@MainActor
final class TransactionDetailViewModel: ObservableObject {
    @Published private(set) var detail: TransactionDetail?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isWorking = false
    @Published var categoryID = TransactionCategory.other.id
    @Published var countsInTotals = true
    /// `nil` enquanto a pessoa não mexe na chave: ela acompanha a regra que o lugar já tem.
    @Published private var placeChoice: Bool?

    private let id: UUID
    private let repository: TransactionRepository

    init(id: UUID, repository: TransactionRepository) {
        self.id = id
        self.repository = repository
    }

    /// Entrada não tem categoria. Fatura e transferência só têm quando a pessoa manda contar.
    var showsCategory: Bool {
        guard let transaction = detail?.transaction, transaction.kind == .expense else { return false }
        return transaction.purpose == .regular || countsInTotals
    }

    /// "Usar sempre neste lugar".
    var appliesToPlace: Bool {
        get { placeChoice ?? matchesPlaceRule }
        // Ligar e desligar em seguida é o mesmo que não ter mexido.
        set { placeChoice = newValue == matchesPlaceRule ? nil : newValue }
    }

    private var matchesPlaceRule: Bool { detail?.placeCategoryID == categoryID }

    /// Só a primeira carga preenche a tela: outra apagaria o que a pessoa já mudou.
    func load() async {
        guard detail == nil else { return }
        do {
            let newDetail = try await repository.fetchTransactionDetail(id: id)
            guard detail == nil else { return }
            categoryID = newDetail.transaction.category.id
            countsInTotals = newDetail.transaction.countsInTotals
            detail = newDetail
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Devolve `nil` quando não há o que contar: já havia uma ação em andamento ou ela foi cancelada.
    func save() async -> TransactionEditResult? {
        guard let detail else { return nil }
        // O que ficou escondido não vale: a pessoa não vê o que estaria gravando.
        let edit = TransactionEdit(
            categoryID: showsCategory ? categoryID : detail.transaction.category.id,
            countsInTotals: countsInTotals,
            placeRule: showsCategory ? placeRule : .keep
        )
        return await perform {
            try await repository.updateTransaction(id: id, with: edit)
            return .saved
        }
    }

    func delete() async -> TransactionEditResult? {
        await perform {
            try await repository.deleteTransaction(id: id)
            return .deleted
        }
    }

    /// Uma ação por vez: o segundo toque de um toque duplo não faz nada.
    private func perform(_ action: () async throws -> TransactionEditResult) async -> TransactionEditResult? {
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        do {
            return try await action()
        } catch is CancellationError {
            return nil
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private var placeRule: TransactionEdit.PlaceRule {
        switch placeChoice {
        case nil: .keep
        case true?: .set
        case false?: .remove
        }
    }
}
