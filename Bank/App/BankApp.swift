import SwiftUI

/// Entry point do app. A única responsabilidade aqui é montar a raiz
/// da interface com as dependências resolvidas pelo `AppContainer`.
@main
struct BankApp: App {
    @StateObject private var container = AppContainer()
    private let privacyShield = PrivacyShield()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(container)
        }
    }
}
