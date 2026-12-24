import SwiftUI

enum AppTab: Hashable {
    case home, statement, cards, credit
}

/// Navegação principal: uma aba por jornada do banco.
struct RootView: View {
    @EnvironmentObject private var container: AppContainer
    @State private var selectedTab = AppTab.home

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(viewModel: container.makeHomeViewModel(), onOpenStatement: { selectedTab = .statement })
                .tabItem { Label("Início", systemImage: "house") }
                .tag(AppTab.home)

            StatementView(viewModel: container.makeStatementViewModel())
                .tabItem { Label("Extrato", systemImage: "list.bullet.rectangle") }
                .tag(AppTab.statement)

            CardsView(viewModel: container.makeCardsViewModel())
                .tabItem { Label("Cartões", systemImage: "creditcard") }
                .tag(AppTab.cards)

            CreditSimulatorView(viewModel: container.makeCreditViewModel())
                .tabItem { Label("Crédito", systemImage: "percent") }
                .tag(AppTab.credit)
        }
    }
}
