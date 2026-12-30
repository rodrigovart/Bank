import BankDesignSystem
import SwiftUI

enum AppTab: Hashable {
    case home, statement, budget, banks
}

/// Navegação principal: uma aba por jornada do banco.
struct RootView: View {
    @EnvironmentObject private var container: AppContainer
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @AppStorage(ThemePalette.storageKey) private var palette = ThemePalette.green
    @State private var selectedTab = AppTab.home

    var body: some View {
        Group {
            if container.needsConnection, let connection = container.makeConnectionViewModel() {
                // Sem a chave, nenhuma aba teria o que mostrar.
                NavigationStack { ConnectionView(viewModel: connection) }
            } else {
                tabs
            }
        }
        .tint(Color.brandPrimary)
        .themePalette(palette)
        .preferredColorScheme(appearance.colorScheme)
        .task { await container.observeConnection() }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            HomeView(viewModel: container.makeHomeViewModel(), onSelectTab: { selectedTab = $0 })
                .tabItem { tabLabel("Mês", icon: .home) }
                .tag(AppTab.home)

            StatementView(viewModel: container.makeStatementViewModel())
                .tabItem { tabLabel("Extrato", icon: .statement) }
                .tag(AppTab.statement)

            BudgetView(viewModel: container.makeBudgetViewModel())
                .tabItem { tabLabel("Orçamento", icon: .budget) }
                .tag(AppTab.budget)

            BanksView(viewModel: container.makeBanksViewModel())
                .tabItem { tabLabel("Bancos", icon: .bank) }
                .tag(AppTab.banks)
        }
    }

    /// A barra de abas do sistema só aceita `Image`.
    private func tabLabel(_ title: String, icon: BankIcon) -> some View {
        Label { Text(title) } icon: { Image(icon: icon) }
    }
}
