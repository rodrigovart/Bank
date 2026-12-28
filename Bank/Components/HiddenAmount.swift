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

    /// Para o VoiceOver, que leria os pontos um a um.
    static func spokenText(for amount: Decimal, isHidden: Bool) -> String {
        isHidden ? accessibilityLabel : CurrencyFormatter.string(from: amount)
    }
}

extension View {
    /// Lê o nome e o valor juntos.
    func accessibilityAmount(_ name: String, _ amount: Decimal, isHidden: Bool) -> some View {
        accessibilityLabel("\(name), \(HiddenAmount.spokenText(for: amount, isHidden: isHidden))")
    }
}
