import Foundation
import os

/// Composition root: resolve as dependências do app em um só lugar.
/// Todas as telas recebem o mesmo `BankRepository`; para plugar uma API
/// real, basta trocar a implementação aqui, sem tocar nas Features.
@MainActor
final class AppContainer: ObservableObject {
    private let repository: BankRepository

    init(repository: BankRepository) {
        self.repository = repository
    }

    convenience init() {
        self.init(repository: Self.makeLocalRepository())
    }

    func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(repository: repository)
    }

    func makeStatementViewModel() -> StatementViewModel {
        StatementViewModel(repository: repository)
    }

    func makePixViewModel() -> PixViewModel {
        PixViewModel(repository: repository)
    }

    func makeCardsViewModel() -> CardsViewModel {
        CardsViewModel(repository: repository)
    }

    func makeCreditViewModel() -> CreditSimulatorViewModel {
        CreditSimulatorViewModel()
    }

    private static func makeLocalRepository() -> BankRepository {
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-ui-testing")
        let latency: Duration = isUITesting ? .zero : .milliseconds(400)
        do {
            let store = try BankStore.makeContainer(inMemory: isUITesting)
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
