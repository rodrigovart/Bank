import BankDesignSystem

extension TransactionCategory {
    var icon: BankIcon { symbol.icon }
}

extension CategorySymbol {
    var icon: BankIcon {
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
        }
    }
}
