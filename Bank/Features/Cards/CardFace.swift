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
        .gradientCard(card.type == .physical ? .brand : .neutral)
        .aspectRatio(1.586, contentMode: .fit)
        .saturation(card.isBlocked ? 0 : 1)
        .overlay {
            if card.isBlocked {
                StatusTag("Bloqueado", icon: .locked)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cartão \(card.type.rawValue), final \(card.lastDigits)\(card.isBlocked ? ", bloqueado" : "")")
    }
}
