import BankCore
import BankDesignSystem

extension TransactionCategory {
    public var icon: BankIcon { symbol.icon }
}

extension CategorySymbol {
    public var icon: BankIcon {
        switch self {
        case .groceries: return .groceries
        case .food: return .food
        case .transport: return .transport
        case .utilities: return .utilities
        case .health: return .health
        case .supplies: return .supplies
        case .entertainment: return .entertainment
        case .subscriptions: return .subscriptions
        case .clothing: return .clothing
        case .beauty: return .beauty
        case .gifts: return .gifts
        case .electronics: return .electronics
        case .housing: return .housing
        case .education: return .education
        case .other: return .other
        case .pets: return .pets
        case .travel: return .travel
        case .fitness: return .fitness
        case .coffee: return .coffee
        case .children: return .children
        case .repairs: return .repairs
        case .music: return .music
        }
    }

    /// O nome do desenho, para o VoiceOver.
    public var title: String {
        switch self {
        case .groceries: return "Carrinho"
        case .food: return "Talheres"
        case .transport: return "Carro"
        case .utilities: return "Raio"
        case .health: return "Saúde"
        case .supplies: return "Caixa"
        case .entertainment: return "Ingresso"
        case .subscriptions: return "Assinatura"
        case .clothing: return "Cabide"
        case .beauty: return "Folha"
        case .gifts: return "Presente"
        case .electronics: return "Aparelhos"
        case .housing: return "Casa"
        case .education: return "Estudo"
        case .other: return "Formas"
        case .pets: return "Animal"
        case .travel: return "Viagem"
        case .fitness: return "Academia"
        case .coffee: return "Café"
        case .children: return "Criança"
        case .repairs: return "Conserto"
        case .music: return "Música"
        }
    }
}
