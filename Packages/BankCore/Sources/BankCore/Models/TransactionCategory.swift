import Foundation

/// Para onde foi um gasto. Entrada não tem categoria: a tela mostra só que é uma entrada.
public struct TransactionCategory: Identifiable, Hashable, Sendable {
    /// Fica gravado em cada transação e não muda quando a pessoa troca o nome.
    public let id: String
    public var name: String
    public var symbol: CategorySymbol
    /// Quanto a pessoa quer gastar por mês, no máximo. `nil` é sem limite.
    public var monthlyLimit: Decimal?

    public init(id: String, name: String, symbol: CategorySymbol, monthlyLimit: Decimal? = nil) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.monthlyLimit = monthlyLimit
    }

    public static let maximumNameLength = 40

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    public static func validName(_ name: String) throws -> String {
        let name = name.withoutExtraSpaces
        if name.isEmpty { throw BankError.emptyCategoryName }
        if name.count > maximumNameLength { throw BankError.longCategoryName }
        return name
    }

    /// "Saúde" e "saude" são o mesmo nome para quem lê.
    public func hasSameName(as other: TransactionCategory) -> Bool {
        name.compare(other.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}

/// O que a pessoa precisa saber antes de apagar uma categoria.
public struct CategoryDeletion: Equatable, Sendable {
    public let transactionCount: Int
    /// Para onde os lançamentos podem ir.
    public let destinations: [TransactionCategory]

    public init(transactionCount: Int, destinations: [TransactionCategory]) {
        self.transactionCount = transactionCount
        self.destinations = destinations
    }
}

/// O desenho da categoria. O valor do `case` é o que o servidor grava.
public enum CategorySymbol: String, CaseIterable, Sendable {
    case groceries, food, transport, utilities, health, supplies, entertainment, subscriptions
    case clothing, beauty, gifts, electronics, housing, education, other
    case pets, travel, fitness, coffee, children, repairs, music
}

/// As categorias de quem abre o app pela primeira vez. Os limites são só um exemplo para a pessoa trocar pelos dela.
extension TransactionCategory {
    public static let groceries = TransactionCategory(id: "groceries", name: "Mercado", symbol: .groceries, monthlyLimit: 900)
    public static let restaurants = TransactionCategory(id: "restaurants", name: "Restaurante", symbol: .food, monthlyLimit: 300)
    public static let transport = TransactionCategory(id: "transport", name: "Transporte", symbol: .transport, monthlyLimit: 250)
    public static let utilities = TransactionCategory(id: "utilities", name: "Contas", symbol: .utilities, monthlyLimit: 350)
    public static let health = TransactionCategory(id: "health", name: "Saúde", symbol: .health, monthlyLimit: 250)
    public static let supplies = TransactionCategory(id: "supplies", name: "Necessidades", symbol: .supplies, monthlyLimit: 150)
    public static let entertainment = TransactionCategory(id: "entertainment", name: "Lazer", symbol: .entertainment, monthlyLimit: 200)
    public static let subscriptions = TransactionCategory(id: "subscriptions", name: "Assinaturas", symbol: .subscriptions, monthlyLimit: 90)
    public static let clothing = TransactionCategory(id: "clothing", name: "Roupa", symbol: .clothing, monthlyLimit: 120)
    public static let beauty = TransactionCategory(id: "beauty", name: "Beleza", symbol: .beauty, monthlyLimit: 80)
    public static let gifts = TransactionCategory(id: "gifts", name: "Presentes", symbol: .gifts, monthlyLimit: 150)
    public static let electronics = TransactionCategory(id: "electronics", name: "Eletrônicos", symbol: .electronics, monthlyLimit: 150)
    public static let rent = TransactionCategory(id: "rent", name: "Aluguel", symbol: .housing, monthlyLimit: 1_800)
    public static let education = TransactionCategory(id: "education", name: "Desenvolvimento", symbol: .education, monthlyLimit: 200)
    /// Recebe o que ainda não tem lugar, como um Pix para uma pessoa.
    public static let other = TransactionCategory(id: "other", name: "Despesas eventuais", symbol: .other, monthlyLimit: 200)

    public static let defaults = [
        groceries, restaurants, transport, utilities, health, supplies, entertainment, subscriptions,
        clothing, beauty, gifts, electronics, rent, education, other,
    ]
}
