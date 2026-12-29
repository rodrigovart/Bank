import BankDesignSystem
import SwiftUI

/// "Ocultar valores": uma escolha só, que vale em todas as telas que mostram dinheiro da pessoa.
/// O que ela digita, a revisão do Pix e o comprovante continuam visíveis, porque precisam ser conferidos.
enum HiddenAmount {
    static let storageKey = "hidesAmounts"
    static let text = "R$ ••••"
    static let accessibilityLabel = "Valor oculto"

    static func text(for amount: Decimal, isHidden: Bool) -> String {
        isHidden ? text : CurrencyFormatter.string(from: amount)
    }
}

extension View {
    /// Lê o nome e o valor juntos. Com o valor oculto, o VoiceOver leria os pontos um a um.
    func accessibilityAmount(_ name: String, _ amount: Decimal, isHidden: Bool) -> some View {
        accessibilityLabel(
            "\(name), \(isHidden ? HiddenAmount.accessibilityLabel : CurrencyFormatter.string(from: amount))"
        )
    }
}

struct HideAmountsButton: View {
    @AppStorage(HiddenAmount.storageKey) private var isHidden = false

    var body: some View {
        Button {
            isHidden.toggle()
        } label: {
            BankTappableIcon(isHidden ? "Mostrar valores" : "Ocultar valores", icon: isHidden ? .hidden : .visible)
        }
    }
}

#Preview {
    HideAmountsButton()
}
