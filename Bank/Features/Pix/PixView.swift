import BankDesignSystem
import SwiftUI

struct PixView: View {
    @StateObject var viewModel: PixViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if let receipt = viewModel.receipt {
                PixReceiptView(receipt: receipt) { dismiss() }
            } else {
                NavigationStack(path: $viewModel.path) {
                    PixKeyStep(viewModel: viewModel)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Fechar") { dismiss() }
                            }
                        }
                        .navigationDestination(for: PixStep.self) { step in
                            switch step {
                            case .amount: PixAmountStep(viewModel: viewModel)
                            case .review: PixReviewStep(viewModel: viewModel)
                            }
                        }
                }
            }
        }
        .interactiveDismissDisabled(viewModel.isWorking)
        .sensoryFeedback(.success, trigger: viewModel.receipt)
    }
}

/// Estrutura comum das etapas: conteúdo rolável e ação fixa embaixo.
struct PixStepLayout<Content: View>: View {
    let buttonTitle: String
    let isEnabled: Bool
    let isWorking: Bool
    let action: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) { content }
                .padding(Spacing.medium)
        }
        .appBackground()
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Button(action: action) {
                if isWorking {
                    ProgressView().accessibilityLabel("Carregando")
                } else {
                    Text(buttonTitle)
                }
            }
            .buttonStyle(.primary)
            .disabled(!isEnabled)
            .padding(Spacing.medium)
            .background(Color.appBackground)
        }
    }
}
