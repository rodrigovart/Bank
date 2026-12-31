import Foundation

extension Decimal {
    public init(cents: Int) {
        self = Decimal(cents) / 100
    }

    /// Valor em centavos, arredondado para o centavo mais próximo.
    public var cents: Int {
        var value = self * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }
}
