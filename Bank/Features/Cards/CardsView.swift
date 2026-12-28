import BankDesignSystem
import SwiftUI

struct CardsView: View {
    @StateObject var viewModel: CardsViewModel
    @State private var notice: Notice?

    var body: some View {
        NavigationStack {
            Group {
                if let card = viewModel.selectedCard {
                    ScrollView {
                        VStack(spacing: Spacing.large) {
                            carousel
                            details(of: card)
                        }
                        .padding(.vertical, Spacing.medium)
                    }
                } else if let error = viewModel.errorMessage {
                    ErrorStateView(message: error) { await viewModel.load() }
                } else if viewModel.isLoading {
                    LoadingStateView()
                } else {
                    EmptyStateView("Nenhum cartão", icon: .card)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appBackground()
            .notice($notice)
            .navigationTitle("Cartões")
            .task { await viewModel.observe() }
        }
    }

    private var carousel: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(viewModel.cards) { card in
                    CardFace(card: card)
                        // Deixa a borda do próximo cartão à vista, para indicar que há mais.
                        .containerRelativeFrame(.horizontal) { width, _ in width * 0.85 }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, Spacing.medium, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $viewModel.selectedID)
        .scrollIndicators(.hidden)
    }

    private func details(of card: BankCard) -> some View {
        VStack(spacing: Spacing.medium) {
            HighlightedValue(label: "Fatura atual", value: CurrencyFormatter.string(from: card.invoiceAmount))
                .surfaceCard()

            Card("Limite") {
                VStack(alignment: .leading, spacing: 12) {
                    ProgressView(value: card.usedLimitFraction)
                        .tint(Color.brandPrimary)
                        .accessibilityLabel("Limite usado")
                    DetailRow(label: "Disponível", value: CurrencyFormatter.string(from: card.availableLimit))
                    DetailRow(label: "Total", value: CurrencyFormatter.string(from: card.totalLimit))
                }
            }

            VStack(alignment: .leading, spacing: Spacing.small) {
                Toggle("Bloquear cartão", isOn: Binding(
                    get: { card.isBlocked },
                    // O `Binding` é síncrono, por isso a `Task`.
                    set: { isBlocked in
                        Task {
                            guard let result = await viewModel.setBlocked(isBlocked, cardID: card.id) else { return }
                            notice = Notice(result)
                        }
                    }
                ))
                .tint(Color.brandPrimary)
                .disabled(viewModel.isUpdating)
                Text("Para desbloquear, confirmamos que é você.")
                    .textRole(.caption)
                if let error = viewModel.errorMessage { InlineError(message: error) }
            }
            .surfaceCard()
        }
        .padding(.horizontal, Spacing.medium)
    }
}

private extension Notice {
    init(_ result: CardBlockResult) {
        switch result {
        case .blocked: self.init(.success, "Cartão bloqueado")
        case .unblocked: self.init(.success, "Cartão desbloqueado")
        case .failed(let message): self.init(.failure, message)
        }
    }
}
