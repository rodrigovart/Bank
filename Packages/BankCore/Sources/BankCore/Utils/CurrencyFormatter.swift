import Foundation

public enum CurrencyFormatter: Sendable {
    public static let realCode = "BRL"

    public static let brl: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.currencyCode = realCode
        return formatter
    }()

    public static func string(from value: Decimal) -> String {
        brl.string(from: value as NSDecimalNumber) ?? "R$ 0,00"
    }

    /// - Parameter currency: o código de três letras, como `USD`.
    public static func string(from value: Decimal, currency: String) -> String {
        guard currency != realCode else { return string(from: value) }
        return value.formatted(.currency(code: currency).locale(Locale(identifier: "pt_BR")))
    }
}
