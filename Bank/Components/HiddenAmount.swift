import BankDesignSystem
import Foundation

/// "Ocultar valores": uma escolha só, que vale em todas as telas que mostram dinheiro da pessoa.
/// O que ela digita, a revisão do Pix e o comprovante continuam visíveis, porque precisam ser conferidos.
/// O que o VoiceOver diz no lugar do valor é com o design system.
enum HiddenAmount {
    static let storageKey = "hidesAmounts"

    static func text(for amount: Decimal, isHidden: Bool) -> String {
        isHidden ? BankHiddenAmount.text : CurrencyFormatter.string(from: amount)
    }
}
