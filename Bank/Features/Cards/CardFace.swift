import BankDesignSystem
import SwiftUI

/// Frente do cartão, na proporção de um cartão de verdade.
struct CardFace: View {
    let card: PaymentCard

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Bank").font(.title3.bold())
                Spacer()
                BankText(card.type.rawValue, .label)
            }
            Spacer()
            Text("•••• \(card.lastDigits)")
                .font(.title3.monospaced())
            BankText(card.holderName, .caption, color: .white)
                .lineLimit(1)
        }
        .gradientCard(card.type == .physical ? .brand : .neutral)
        .aspectRatio(1.586, contentMode: .fit)
        .saturation(card.isBlocked ? 0 : 1)
        .overlay {
            if card.isBlocked {
                BankStatusTag("Bloqueado", icon: .locked)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cartão \(card.type.rawValue), final \(card.lastDigits)\(card.isBlocked ? ", bloqueado" : "")")
    }
}
