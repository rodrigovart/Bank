import BankDesignSystem
import SwiftUI

enum AppTab: Hashable {
    case home, statement, budget, cards, credit
}

/// Navegação principal: uma aba por jornada do banco.
struct RootView: View {
    @EnvironmentObject private var container: AppContainer
    @AppStorage(AppAppearance.storageKey) private var appearance = AppAppearance.system
    @AppStorage(ThemePalette.storageKey) private var palette = ThemePalette.green
    @State private var selectedTab = AppTab.home

    var body: some View {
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

            CardsView(viewModel: container.makeCardsViewModel())
                .tabItem { tabLabel("Cartões", icon: .card) }
                .tag(AppTab.cards)

            CreditSimulatorView(viewModel: container.makeCreditViewModel())
                .tabItem { tabLabel("Crédito", icon: .credit) }
                .tag(AppTab.credit)
        }
        .tint(Color.brandPrimary)
        .themePalette(palette)
        .preferredColorScheme(appearance.colorScheme)
    }

    /// A barra de abas do sistema só aceita `Image`.
    private func tabLabel(_ title: String, icon: BankIcon) -> some View {
        Label { Text(title) } icon: { Image(icon: icon) }
    }
}
