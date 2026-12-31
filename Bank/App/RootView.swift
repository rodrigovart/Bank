import BankDesignSystem
import BankSettings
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
            if let connection = container.makeRequiredConnectionView() {
                NavigationStack { connection }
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
            container.makeHomeView(onShowBanks: { selectedTab = .banks })
                .tabItem { tabLabel("Mês", icon: .home) }
                .tag(AppTab.home)

            container.makeStatementView()
                .tabItem { tabLabel("Extrato", icon: .statement) }
                .tag(AppTab.statement)

            container.makeBudgetView()
                .tabItem { tabLabel("Orçamento", icon: .budget) }
                .tag(AppTab.budget)

            container.makeBanksView()
                .tabItem { tabLabel("Bancos", icon: .bank) }
                .tag(AppTab.banks)
        }
    }

    /// A barra de abas do sistema só aceita `Image`.
    private func tabLabel(_ title: String, icon: BankIcon) -> some View {
        Label { Text(title) } icon: { Image(icon: icon) }
    }
}
