import BankCore
import BankDesignSystem
import Foundation

/// "Ocultar valores": uma escolha só, que vale em todas as telas que mostram dinheiro da pessoa.
/// O que ela digita continua visível, porque precisa ser conferido.
/// O que o VoiceOver diz no lugar do valor é com o design system.
public enum HiddenAmount {
    public static let storageKey = "hidesAmounts"

    public static func text(for amount: Decimal, currency: String = CurrencyFormatter.realCode, isHidden: Bool) -> String {
        isHidden ? BankHiddenAmount.text : CurrencyFormatter.string(from: amount, currency: currency)
    }
}
