import BankDesignSystem
import SwiftUI

struct CardsView: View {
    @StateObject var viewModel: CardsViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var notice: BankNotice?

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
                    BankErrorState(message: error) { await viewModel.load() }
                } else if viewModel.isLoading {
                    BankLoadingState()
                } else {
                    BankEmptyState("Nenhum cartão", icon: .card)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appBackground()
            .notice($notice)
            .navigationTitle("Cartões")
            .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
            .task { await viewModel.observe() }
        }
    }

    private var carousel: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(viewModel.cards) { card in
                    BankPaymentCard(
                        brand: "Bank",
                        kind: card.type.rawValue,
                        lastDigits: card.lastDigits,
                        holderName: card.holderName,
                        gradient: card.type == .physical ? .brand : .neutral,
                        isBlocked: card.isBlocked
                    )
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

    private func details(of card: PaymentCard) -> some View {
        VStack(spacing: Spacing.medium) {
            BankHighlightedValue(
                label: "Fatura atual",
                value: HiddenAmount.text(for: card.invoiceAmount, isHidden: hidesAmounts)
            )
            .accessibilityAmount("Fatura atual", card.invoiceAmount, isHidden: hidesAmounts)
            .surfaceCard()

            BankCard("Limite") {
                VStack(alignment: .leading, spacing: 12) {
                    // A barra mostraria quanto do limite já foi usado.
                    if !hidesAmounts {
                        BankProgressBar("Limite usado", fraction: card.usedLimitFraction)
                    }
                    BankDetailRow(
                        label: "Disponível",
                        value: HiddenAmount.text(for: card.availableLimit, isHidden: hidesAmounts)
                    )
                    .accessibilityAmount("Disponível", card.availableLimit, isHidden: hidesAmounts)
                    BankDetailRow(label: "Total", value: HiddenAmount.text(for: card.totalLimit, isHidden: hidesAmounts))
                        .accessibilityAmount("Total", card.totalLimit, isHidden: hidesAmounts)
                }
            }

            VStack(alignment: .leading, spacing: Spacing.small) {
                BankToggle("Bloquear cartão", note: "Para desbloquear, confirmamos que é você.", isOn: Binding(
                    get: { card.isBlocked },
                    // O `Binding` é síncrono, por isso a `Task`.
                    set: { isBlocked in
                        Task {
                            guard let result = await viewModel.setBlocked(isBlocked, cardID: card.id) else { return }
                            notice = BankNotice(result)
                        }
                    }
                ))
                .disabled(viewModel.isUpdating)
                if let error = viewModel.errorMessage { BankInlineError(message: error) }
            }
            .surfaceCard()
        }
        .padding(.horizontal, Spacing.medium)
    }
}

private extension BankNotice {
    init(_ result: CardBlockResult) {
        switch result {
        case .blocked: self.init(.success, "Cartão bloqueado")
        case .unblocked: self.init(.success, "Cartão desbloqueado")
        case .failed(let message): self.init(.failure, message)
        }
    }
}
