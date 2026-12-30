import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

struct CategoriesView: View {
    @EnvironmentObject private var container: AppContainer
    @StateObject var viewModel: CategoriesViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var notice: BankNotice?

    var body: some View {
        Group {
            if !viewModel.categories.isEmpty {
                List(viewModel.categories) { category in
                    NavigationLink { editor(for: category) } label: { row(category) }
                }
                .refreshable {
                    await viewModel.load()
                    // O que já foi lido continua na tela.
                    if let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
                }
            } else if let error = viewModel.errorMessage {
                BankErrorState(message: error) { await viewModel.load() }
            } else {
                BankLoadingState()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .appBackground()
        .notice($notice)
        .navigationTitle("Categorias")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            NavigationLink { editor(for: nil) } label: { BankTappableIcon("Nova categoria", icon: .add) }
        }
        .task { await viewModel.observe() }
    }

    private func editor(for category: TransactionCategory?) -> some View {
        CategoryEditorView(viewModel: container.makeCategoryEditorViewModel(category: category)) { notice = $0 }
    }

    private func row(_ category: TransactionCategory) -> some View {
        BankListRow(category.name, subtitle: limitText(category), icon: category.icon)
    }

    private func limitText(_ category: TransactionCategory) -> String {
        guard let limit = category.monthlyLimit else { return "Sem limite por mês" }
        return "Limite por mês: \(HiddenAmount.text(for: limit, isHidden: hidesAmounts))"
    }
}

#Preview {
    let container = AppContainer()
    NavigationStack { CategoriesView(viewModel: container.makeCategoriesViewModel()) }
        .environmentObject(container)
}
