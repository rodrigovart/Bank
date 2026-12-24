import Foundation

enum CurrencyFormatter {
    static let brl: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.currencyCode = "BRL"
        return formatter
    }()

    static func string(from value: Decimal) -> String {
        brl.string(from: value as NSDecimalNumber) ?? "R$ 0,00"
    }
}
