import SwiftUI

struct CardsView: View {
    @State private var cards: [BankCard] = []
    @State private var isLoading = false
    private let repository: BankRepository = MockBankRepository()

    var body: some View {
        NavigationStack {
            List(cards) { card in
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
            .navigationTitle("Cartões")
            .task {
                isLoading = true
                cards = (try? await repository.fetchCards()) ?? []
                isLoading = false
            }
            .overlay {
                if isLoading && cards.isEmpty {
                    ProgressView("Carregando...")
                }
            }
        }
    }
}
