import Foundation

/// Regras do campo de valor: os dígitos entram pela direita, como centavos.
/// Assim, "1.234,56", "R$ 1.234,56" e "123456" significam o mesmo valor.
enum CurrencyInput {
    private static let maximumDigits = 11 // R$ 999.999.999,99

    static func amount(from text: String) -> Decimal {
        let digits = text.filter { ("0"..."9").contains($0) }
        let significant = digits.drop { $0 == "0" }.prefix(maximumDigits)
        return Decimal(cents: Int(significant) ?? 0)
    }

    static func text(for amount: Decimal) -> String {
        amount > 0 ? CurrencyFormatter.string(from: amount) : ""
    }
}
