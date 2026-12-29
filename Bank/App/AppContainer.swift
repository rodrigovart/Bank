import Foundation
import os

/// Composition root: resolve as dependências do app em um só lugar.
/// Todas as telas recebem o mesmo repositório; para plugar uma API
/// real, basta trocar a implementação aqui, sem tocar nas Features.
@MainActor
final class AppContainer: ObservableObject {
    typealias Repository = BankRepository & PixRepository & CardRepository & CategoryRepository
        & TransactionRepository & NewTransactionRepository & BillRepository

    private let repository: any Repository
    private let authenticator: UserAuthenticator

    init(repository: any Repository, authenticator: UserAuthenticator) {
        self.repository = repository
        self.authenticator = authenticator
    }

    convenience init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            // Cada teste começa com as preferências de fábrica, sem herdar as do anterior.
            if let domain = Bundle.main.bundleIdentifier {
                UserDefaults.standard.removePersistentDomain(forName: domain)
            }
            self.init(repository: Self.makeLocalRepository(inMemory: true, latency: .zero), authenticator: AutomaticApproval())
            return
        }
        #endif
        self.init(repository: Self.makeLocalRepository(), authenticator: DeviceAuthenticator())
    }

    func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(repository: repository)
    }

    func makeStatementViewModel() -> StatementViewModel {
        StatementViewModel(repository: repository)
    }

    func makePixViewModel() -> PixViewModel {
        PixViewModel(repository: repository, authenticator: authenticator)
    }

    func makeCardsViewModel() -> CardsViewModel {
        CardsViewModel(repository: repository, authenticator: authenticator)
    }

    func makeCreditViewModel() -> CreditSimulatorViewModel {
        CreditSimulatorViewModel()
    }

    func makeCategoriesViewModel() -> CategoriesViewModel {
        CategoriesViewModel(repository: repository)
    }

    func makeCategoryEditorViewModel(category: TransactionCategory?) -> CategoryEditorViewModel {
        CategoryEditorViewModel(category: category, repository: repository)
    }

    func makeTransactionDetailViewModel(id: UUID) -> TransactionDetailViewModel {
        TransactionDetailViewModel(id: id, repository: repository)
    }

    func makeNewTransactionViewModel() -> NewTransactionViewModel {
        NewTransactionViewModel(repository: repository)
    }

    func makeBillsViewModel() -> BillsViewModel {
        BillsViewModel(bank: repository, repository: repository)
    }

    func makeBillEditorViewModel(bill: RecurringBill?) -> BillEditorViewModel {
        BillEditorViewModel(bill: bill, repository: repository, options: repository)
    }

    func makeBudgetViewModel() -> BudgetViewModel {
        BudgetViewModel(bank: repository, categories: repository, bills: repository)
    }

    func makeYearViewModel() -> YearViewModel {
        YearViewModel(repository: repository)
    }

    private static func makeLocalRepository(
        inMemory: Bool = false,
        latency: Duration = .milliseconds(400)
    ) -> any Repository {
        do {
            let store = try BankStore.makeContainer(inMemory: inMemory)
            return SwiftDataBankRepository(modelContainer: store, latency: latency)
        } catch {
            // Sem o arquivo, o app ainda abre: os dados valem só para esta sessão.
            Logger(subsystem: "com.rodrigovart.Bank", category: "persistence")
                .error("Falha ao abrir o banco local: \(error)")
            do {
                return SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true), latency: latency)
            } catch {
                fatalError("Não foi possível criar o banco em memória: \(error)")
            }
        }
    }
}

#if DEBUG
/// Só para os testes de interface, que não conseguem usar o Face ID.
private struct AutomaticApproval: UserAuthenticator {
    func authenticate(reason: String) async throws {}
}
#endif
