import Foundation

enum TransactionCategory: String, CaseIterable, Identifiable {
    case groceries = "Mercado"
    case food = "Alimentação"
    case home = "Casa"
    case transport = "Transporte"
    case health = "Saúde"
    case subscriptions = "Assinaturas"
    case pix = "Pix"
    case salary = "Salário"
    case other = "Outros"

    var id: String { rawValue }
}
