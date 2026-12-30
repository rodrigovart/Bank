import BankCore
import Foundation

enum BillEditResult: Equatable {
    /// `invalid`: o que falta está escrito embaixo de cada campo.
    case saved, deleted, invalid, failed(String)
}

/// Cria uma conta fixa ou edita uma que já existe.
@MainActor
final class BillEditorViewModel: ObservableObject {
    /// O que dá para escolher: as mesmas categorias e origens de um lançamento novo.
    @Published private(set) var options: NewTransactionOptions?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isWorking = false
    @Published private(set) var nameError: String?
    @Published private(set) var amountError: String?

    @Published var name: String { didSet { nameError = nil } }
    @Published var amount: Decimal { didSet { amountError = nil } }
    @Published var amountVaries: Bool
    @Published var dueDay: Int
    @Published var categoryID: String
    @Published private var chosenSourceID: UUID?

    let isNew: Bool
    private let id: UUID
    private let repository: BillRepository
    private let optionsRepository: NewTransactionRepository

    /// - Parameter bill: a conta para editar, ou `nil` para criar uma.
    init(bill: RecurringBill?, repository: BillRepository, options: NewTransactionRepository) {
        isNew = bill == nil
        id = bill?.id ?? UUID()
        name = bill?.name ?? ""
        amount = bill?.amount ?? 0
        amountVaries = bill?.amountVaries ?? false
        dueDay = bill?.dueDay ?? 10
        categoryID = bill?.category.id ?? TransactionCategory.utilities.id
        chosenSourceID = bill?.source?.id
        self.repository = repository
        optionsRepository = options
    }

    /// Enquanto a pessoa não escolhe, a primeira conta: é de onde uma conta fixa costuma sair.
    var sourceID: UUID {
        get {
            let sources = options?.sources ?? []
            let account = sources.first { $0.kind == .account }
            return (sources.first { $0.id == chosenSourceID } ?? account ?? .cash).id
        }
        set { chosenSourceID = newValue }
    }

    func load() async {
        guard options == nil else { return }
        do {
            let newOptions = try await optionsRepository.fetchNewTransactionOptions()
            // A pessoa pode ter apagado a categoria sugerida.
            if !newOptions.categories.contains(where: { $0.id == categoryID }) { categoryID = TransactionCategory.other.id }
            options = newOptions
            errorMessage = nil
        } catch is CancellationError {
            // A tela saiu de cena: não há erro para mostrar.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Devolve `nil` quando não há o que contar: já havia uma ação em andamento ou ela foi cancelada.
    func save() async -> BillEditResult? {
        guard !isWorking, let options else { return nil }
        guard isValid() else { return .invalid }
        let bill = RecurringBill(
            id: id, name: name, amount: amount, amountVaries: amountVaries, dueDay: dueDay,
            category: options.categories.first { $0.id == categoryID } ?? .other,
            source: options.sources.first { $0.id == sourceID }
        )
        return await perform {
            if isNew {
                try await repository.addBill(bill)
            } else {
                try await repository.updateBill(bill)
            }
            return .saved
        }
    }

    func delete() async -> BillEditResult? {
        await perform {
            try await repository.deleteBill(id: id)
            return .deleted
        }
    }

    /// Uma ação por vez: o segundo toque de um toque duplo não faz nada.
    private func perform(_ action: () async throws -> BillEditResult) async -> BillEditResult? {
        guard !isWorking else { return nil }
        isWorking = true
        defer { isWorking = false }
        do {
            return try await action()
        } catch BankError.duplicateBillName {
            nameError = BankError.duplicateBillName.localizedDescription
            return .invalid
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
            _ = try RecurringBill.validName(name)
            nameError = nil
        } catch {
            nameError = error.localizedDescription
        }
        return amountError == nil && nameError == nil
    }
}
