import Foundation

/// Uma parcela de uma compra. Cada parcela é uma transação própria, com o valor dela.
struct Installment: Equatable {
    let number: Int
    let total: Int

    /// Curto, para a linha da lista.
    var text: String { "\(number)/\(total)" }

    /// Para o VoiceOver, que leria "1/3" como uma fração.
    var spokenText: String { "parcela \(number) de \(total)" }
}
