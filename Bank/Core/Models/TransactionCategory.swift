import Foundation

/// Para onde foi um gasto. Entrada não tem categoria: a tela mostra só que é uma entrada.
struct TransactionCategory: Identifiable, Hashable {
    /// Fica gravado em cada transação e não muda quando a pessoa troca o nome.
    let id: String
    var name: String
    var symbol: CategorySymbol
}

/// O desenho da categoria. O valor do `case` fica gravado no banco local.
enum CategorySymbol: String, CaseIterable {
    case groceries, food, transport, utilities, health, supplies, entertainment, subscriptions
    case clothing, beauty, gifts, electronics, housing, education, other
}

/// As categorias de quem abre o app pela primeira vez.
extension TransactionCategory {
    static let groceries = TransactionCategory(id: "groceries", name: "Mercado", symbol: .groceries)
    static let restaurants = TransactionCategory(id: "restaurants", name: "Restaurante", symbol: .food)
    static let transport = TransactionCategory(id: "transport", name: "Transporte", symbol: .transport)
    static let utilities = TransactionCategory(id: "utilities", name: "Contas", symbol: .utilities)
    static let health = TransactionCategory(id: "health", name: "Saúde", symbol: .health)
    static let supplies = TransactionCategory(id: "supplies", name: "Necessidades", symbol: .supplies)
    static let entertainment = TransactionCategory(id: "entertainment", name: "Lazer", symbol: .entertainment)
    static let subscriptions = TransactionCategory(id: "subscriptions", name: "Assinaturas", symbol: .subscriptions)
    static let clothing = TransactionCategory(id: "clothing", name: "Roupa", symbol: .clothing)
    static let beauty = TransactionCategory(id: "beauty", name: "Beleza", symbol: .beauty)
    static let gifts = TransactionCategory(id: "gifts", name: "Presentes", symbol: .gifts)
    static let electronics = TransactionCategory(id: "electronics", name: "Eletrônicos", symbol: .electronics)
    static let rent = TransactionCategory(id: "rent", name: "Aluguel", symbol: .housing)
    static let education = TransactionCategory(id: "education", name: "Desenvolvimento", symbol: .education)
    /// Recebe o que ainda não tem lugar, como um Pix para uma pessoa.
    static let other = TransactionCategory(id: "other", name: "Despesas eventuais", symbol: .other)

    static let defaults = [
        groceries, restaurants, transport, utilities, health, supplies, entertainment, subscriptions,
        clothing, beauty, gifts, electronics, rent, education, other,
    ]
}
