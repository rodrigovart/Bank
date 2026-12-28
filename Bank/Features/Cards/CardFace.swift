import BankDesignSystem
import SwiftUI

/// Frente do cartão, na proporção de um cartão de verdade.
struct CardFace: View {
    let card: BankCard

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Bank").font(.title3.bold())
                Spacer()
                Text(card.type.rawValue).font(.subheadline.weight(.medium))
            }
            Spacer()
            Text("•••• \(card.lastDigits)")
                .font(.title3.monospaced())
            Text(card.holderName)
                .font(.footnote)
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(20)
        .aspectRatio(1.586, contentMode: .fit)
        .background(background, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .saturation(card.isBlocked ? 0 : 1)
        .overlay {
            if card.isBlocked {
                Label("Bloqueado", icon: .locked, size: 18, relativeTo: .subheadline)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.75), in: Capsule())
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cartão \(card.type.rawValue), final \(card.lastDigits)\(card.isBlocked ? ", bloqueado" : "")")
    }

    private var background: LinearGradient {
        let colors: [Color] = card.type == .physical
            ? [Color.cardGradientStart, Color.cardGradientEnd]
            : [Color.virtualCardStart, Color.virtualCardEnd]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
