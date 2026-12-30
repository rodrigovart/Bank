import Foundation

/// Uma parcela de uma compra. Cada parcela é uma transação própria, com o valor dela.
public struct Installment: Equatable, Sendable {
    public let number: Int
    public let total: Int

    public init(number: Int, total: Int) {
        self.number = number
        self.total = total
    }

    /// Curto, para a linha da lista.
    public var text: String { "\(number)/\(total)" }

    /// Para o VoiceOver, que leria "1/3" como uma fração.
    public var spokenText: String { "parcela \(number) de \(total)" }
}
