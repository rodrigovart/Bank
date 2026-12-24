import Foundation

/// Composition root: resolve as dependências do app em um só lugar.
/// Hoje o `BankRepository` é o mock local; para plugar uma API real,
/// basta trocar a implementação aqui, sem tocar nas Features.
@MainActor
final class AppContainer: ObservableObject {
    private let repository: BankRepository

    init(repository: BankRepository = MockBankRepository()) {
        self.repository = repository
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

    func makeCreditViewModel() -> CreditSimulatorViewModel {
        CreditSimulatorViewModel()
    }
}
