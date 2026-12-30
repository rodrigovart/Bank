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
        let name = name.withoutExtraSpaces
        if name.isEmpty { throw BankError.emptyCategoryName }
        if name.count > maximumNameLength { throw BankError.longCategoryName }
        return name
    }

    /// "Saúde" e "saude" são o mesmo nome para quem lê.
    func hasSameName(as other: TransactionCategory) -> Bool {
        name.compare(other.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}

/// O que a pessoa precisa saber antes de apagar uma categoria.
struct CategoryDeletion: Equatable {
    let transactionCount: Int
    /// Para onde os lançamentos podem ir.
    let destinations: [TransactionCategory]
}

/// O desenho da categoria. O valor do `case` fica gravado no banco local.
enum CategorySymbol: String, CaseIterable {
    case groceries, food, transport, utilities, health, supplies, entertainment, subscriptions
    case clothing, beauty, gifts, electronics, housing, education, other
    case pets, travel, fitness, coffee, children, repairs, music
}

/// As categorias de quem abre o app pela primeira vez. Os limites são só um exemplo para a pessoa trocar pelos dela.
extension TransactionCategory {
    static let groceries = TransactionCategory(id: "groceries", name: "Mercado", symbol: .groceries, monthlyLimit: 900)
    static let restaurants = TransactionCategory(id: "restaurants", name: "Restaurante", symbol: .food, monthlyLimit: 300)
    static let transport = TransactionCategory(id: "transport", name: "Transporte", symbol: .transport, monthlyLimit: 250)
    static let utilities = TransactionCategory(id: "utilities", name: "Contas", symbol: .utilities, monthlyLimit: 350)
    static let health = TransactionCategory(id: "health", name: "Saúde", symbol: .health, monthlyLimit: 250)
    static let supplies = TransactionCategory(id: "supplies", name: "Necessidades", symbol: .supplies, monthlyLimit: 150)
    static let entertainment = TransactionCategory(id: "entertainment", name: "Lazer", symbol: .entertainment, monthlyLimit: 200)
    static let subscriptions = TransactionCategory(id: "subscriptions", name: "Assinaturas", symbol: .subscriptions, monthlyLimit: 90)
    static let clothing = TransactionCategory(id: "clothing", name: "Roupa", symbol: .clothing, monthlyLimit: 120)
    static let beauty = TransactionCategory(id: "beauty", name: "Beleza", symbol: .beauty, monthlyLimit: 80)
    static let gifts = TransactionCategory(id: "gifts", name: "Presentes", symbol: .gifts, monthlyLimit: 150)
    static let electronics = TransactionCategory(id: "electronics", name: "Eletrônicos", symbol: .electronics, monthlyLimit: 150)
    static let rent = TransactionCategory(id: "rent", name: "Aluguel", symbol: .housing, monthlyLimit: 1_800)
    static let education = TransactionCategory(id: "education", name: "Desenvolvimento", symbol: .education, monthlyLimit: 200)
    /// Recebe o que ainda não tem lugar, como um Pix para uma pessoa.
    static let other = TransactionCategory(id: "other", name: "Despesas eventuais", symbol: .other, monthlyLimit: 200)

    static let defaults = [
        groceries, restaurants, transport, utilities, health, supplies, entertainment, subscriptions,
        clothing, beauty, gifts, electronics, rent, education, other,
    ]
}
