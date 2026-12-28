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
