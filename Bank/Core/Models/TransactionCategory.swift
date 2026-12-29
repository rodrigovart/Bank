import Foundation

/// Para onde foi um gasto. Entrada não tem categoria: a tela mostra só que é uma entrada.
struct TransactionCategory: Identifiable, Hashable {
    /// Fica gravado em cada transação e não muda quando a pessoa troca o nome.
    let id: String
    var name: String
    var symbol: CategorySymbol
    /// Quanto a pessoa quer gastar por mês, no máximo. `nil` é sem limite.
    var monthlyLimit: Decimal?

    static let maximumNameLength = 40

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    static func validName(_ name: String) throws -> String {
        let name = name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if name.isEmpty { throw BankError.emptyCategoryName }
        if name.count > maximumNameLength { throw BankError.longCategoryName }
        return name
    }

    /// "Saúde" e "saude" são o mesmo nome para quem lê.
    func hasSameName(as other: TransactionCategory) -> Bool {
        name.compare(other.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}

/// O desenho da categoria. O valor do `case` fica gravado no banco local.
enum CategorySymbol: String, CaseIterable {
    case groceries, food, transport, utilities, health, supplies, entertainment, subscriptions
    case clothing, beauty, gifts, electronics, housing, education, other
    case pets, travel, fitness, coffee, children, repairs, music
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
