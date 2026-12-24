import SwiftUI

struct CardsView: View {
    @StateObject var viewModel: CardsViewModel

    var body: some View {
        NavigationStack {
            List(viewModel.cards) { card in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Cartão \(card.type.rawValue)")
                            .font(.headline)
                        Spacer()
                        Text("•••• \(card.lastDigits)")
                            .font(.subheadline.monospaced())
                    }
                    Text("Fatura: \(CurrencyFormatter.string(from: card.invoiceAmount))")
                    Text("Limite disponível: \(CurrencyFormatter.string(from: card.availableLimit))")
                        .foregroundStyle(.secondary)
                    if card.isBlocked {
                        Text("Bloqueado").foregroundStyle(.red)
                    }
                }
                .padding(.vertical, 4)
            }
            .appBackground()
            .navigationTitle("Cartões")
            .task { await viewModel.observe() }
            .overlay {
                if viewModel.isLoading && viewModel.cards.isEmpty {
                    ProgressView("Carregando...")
                } else if let error = viewModel.errorMessage {
                    ErrorStateView(message: error) { await viewModel.load() }
                }
            }
        }
    }
}
