import BankNetwork
import Foundation
import os
import UIKit

/// Composition root: resolve as dependências do app em um só lugar.
///
/// Com um servidor configurado, todas as telas leem e gravam nele. Sem um, o app abre com dados de exemplo, só na memória.
@MainActor
final class AppContainer: ObservableObject {
    typealias Repository = HomeRepository & StatementRepository & BanksRepository & YearRepository & BudgetRepository
        & TransactionRepository & NewTransactionRepository & CategoryRepository & BillRepository

    /// O servidor está configurado, e este iPhone não tem a chave.
    @Published private(set) var needsConnection = false

    private let repository: any Repository
    /// `nil` sem um servidor configurado.
    private let connection: BFFConnectionService?

    init(repository: any Repository) {
        self.repository = repository
        connection = nil
    }

    init(connection: BFFConnectionService) {
        repository = BFFRepository(client: connection.client)
        self.connection = connection
        updateConnection()
    }

    convenience init() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-ui-testing") {
            // Cada teste começa com as preferências de fábrica, sem herdar as do anterior.
            if let domain = Bundle.main.bundleIdentifier {
                UserDefaults.standard.removePersistentDomain(forName: domain)
            }
            if arguments.contains("-ui-testing-server"), let server = URL(string: "https://bff.exemplo"),
               let connection = Self.makeConnection(to: server, vault: MemoryVault(), transport: DemoServer.transport) {
                self.init(connection: connection)
            } else {
                self.init(repository: Self.makeSampleRepository(latency: .zero))
            }
            return
        }
        #endif
        if let server = BFFAddress.url(), let connection = Self.makeConnection(to: server, vault: KeychainVault(server: server)) {
            self.init(connection: connection)
        } else {
            self.init(repository: Self.makeSampleRepository())
        }
    }

    /// A chave chega e sai por outras telas, ou porque o servidor a cancelou.
    func observeConnection() async {
        guard let connection else { return }
        let changes = connection.session.pairingChanges()
        updateConnection()
        for await _ in changes { updateConnection() }
    }

    private func updateConnection() {
        // Se o Keychain não respondeu, não dá para dizer que falta a chave: as telas mostram o erro da leitura.
        needsConnection = (try? connection?.isPaired()) == false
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
        HomeViewModel(repository: repository)
    }

    func makeStatementViewModel() -> StatementViewModel {
        StatementViewModel(repository: repository)
    }

    func makeBanksViewModel() -> BanksViewModel {
        BanksViewModel(repository: repository)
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
        BillsViewModel(repository: repository)
    }

    func makeBillEditorViewModel(bill: RecurringBill?) -> BillEditorViewModel {
        BillEditorViewModel(bill: bill, repository: repository, options: repository)
    }

    func makeBudgetViewModel() -> BudgetViewModel {
        BudgetViewModel(repository: repository)
    }

    func makeCategoryBudgetViewModel(id: String) -> CategoryBudgetViewModel {
        CategoryBudgetViewModel(id: id, repository: repository)
    }

    func makeYearViewModel() -> YearViewModel {
        YearViewModel(repository: repository)
    }

    private static func makeConnection(
        to server: URL, vault: any DeviceKeyVault, transport: @escaping Fetch.Transport = Fetch.liveTransport
    ) -> BFFConnectionService? {
        let session = DeviceSession(vault: vault)
        do {
            let fetch = try Fetch(baseURL: server, transport: session.revokingRefusedKeys(transport)) { try await session.deviceKey() }
            return BFFConnectionService(client: BankClient(fetch: fetch), session: session, deviceName: UIDevice.current.model)
        } catch {
            Logger(subsystem: "com.rodrigovart.Bank", category: "network")
                .error("O endereço do servidor não é aceito: \(error)")
            return nil
        }
    }

    private static func makeSampleRepository(latency: Duration = .milliseconds(400)) -> any Repository {
        do {
            return SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(inMemory: true), latency: latency)
        } catch {
            fatalError("Não foi possível criar os dados de exemplo na memória: \(error)")
        }
    }
}
