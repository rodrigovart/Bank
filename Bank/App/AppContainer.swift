import BankBanks
import BankBills
import BankBudget
import BankCategories
import BankCore
import BankHome
import BankNetwork
import BankSample
import BankSettings
import BankTransactions
import BankYear
import Foundation
import os
import SwiftUI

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
                self.init(repository: SampleRepository())
            }
            return
        }
        #endif
        OldStore.delete()
        if let server = BFFAddress.url(), let connection = Self.makeConnection(to: server, vault: KeychainVault(server: server)) {
            self.init(connection: connection)
        } else {
            self.init(repository: SampleRepository(latency: .milliseconds(400)))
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

    // MARK: - Telas

    /// `nil` com os dados de exemplo ou com a chave no lugar. Sem ela, nenhuma aba teria o que mostrar.
    func makeRequiredConnectionView() -> ConnectionView? {
        needsConnection ? connection.map { ConnectionView(service: $0) } : nil
    }

    func makeHomeView(onShowBanks: @escaping () -> Void) -> some View {
        HomeView(repository: repository, onShowBanks: onShowBanks) { [repository, connection] destination in
            switch destination {
            case .newTransaction(let onFinish): NewTransactionView(repository: repository, onFinish: onFinish)
            case .bills: BillsView(repository: repository, options: repository)
            case .year: YearView(repository: repository)
            case .settings: SettingsView(connection: connection) { CategoriesView(repository: repository) }
            }
        }
    }

    func makeStatementView() -> some View {
        StatementView(repository: repository, details: repository, newTransactions: repository)
    }

    func makeBudgetView() -> some View {
        BudgetView(repository: repository) { [repository] in CategoriesView(repository: repository) }
    }

    func makeBanksView() -> some View {
        BanksView(repository: repository)
    }

    // MARK: - Servidor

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
}
