import BankNetwork
import Foundation
import os
import UIKit

/// Composition root: resolve as dependências do app em um só lugar.
/// Todas as telas recebem o mesmo repositório; para plugar uma API
/// real, basta trocar a implementação aqui, sem tocar nas Features.
@MainActor
final class AppContainer: ObservableObject {
    typealias Repository = BankRepository & CategoryRepository & TransactionRepository
        & NewTransactionRepository & BillRepository

    private let repository: any Repository
    /// `nil` sem um servidor configurado.
    private let connection: BFFConnectionService?

    init(repository: any Repository, connection: BFFConnectionService? = nil) {
        self.repository = repository
        self.connection = connection
    }

    convenience init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") {
            // Cada teste começa com as preferências de fábrica, sem herdar as do anterior.
            if let domain = Bundle.main.bundleIdentifier {
                UserDefaults.standard.removePersistentDomain(forName: domain)
            }
            self.init(
                repository: Self.makeLocalRepository(inMemory: true, latency: .zero),
                connection: URL(string: "https://bff.exemplo").flatMap {
                    Self.makeConnection(to: $0, vault: MemoryVault(), transport: DemoServer.transport)
                }
            )
            return
        }
        #endif
        self.init(
            repository: Self.makeLocalRepository(),
            connection: BFFAddress.url().flatMap { Self.makeConnection(to: $0, vault: KeychainVault(server: $0)) }
        )
    }

    /// Esquece a chave que estava na memória: na volta, a pessoa se identifica de novo.
    func lock() {
        connection?.session.lock()
    }

    /// `nil` sem um servidor configurado: não há a que se conectar.
    func makeConnectionViewModel() -> ConnectionViewModel? {
        connection.map(ConnectionViewModel.init)
    }

    func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(repository: LocalHomeRepository(bank: repository))
    }

    func makeStatementViewModel() -> StatementViewModel {
        StatementViewModel(repository: LocalStatementRepository(bank: repository))
    }

    func makeCardsViewModel() -> CardsViewModel {
        CardsViewModel(repository: repository)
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
        BudgetViewModel(repository: budgetRepository)
    }

    func makeCategoryBudgetViewModel(id: String) -> CategoryBudgetViewModel {
        CategoryBudgetViewModel(id: id, repository: budgetRepository)
    }

    private var budgetRepository: any BudgetRepository {
        LocalBudgetRepository(bank: repository, categories: repository, bills: repository)
    }

    func makeYearViewModel() -> YearViewModel {
        YearViewModel(repository: LocalYearRepository(bank: repository))
    }

    private static func makeConnection(
        to server: URL, vault: any DeviceKeyVault, transport: @escaping Fetch.Transport = Fetch.liveTransport
    ) -> BFFConnectionService? {
        let session = DeviceSession(vault: vault)
        do {
            let fetch = try Fetch(baseURL: server, transport: transport) { try await session.deviceKey() }
            return BFFConnectionService(client: BankClient(fetch: fetch), session: session, deviceName: UIDevice.current.model)
        } catch {
            Logger(subsystem: "com.rodrigovart.Bank", category: "network")
                .error("O endereço do servidor não é aceito: \(error)")
            return nil
        }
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
