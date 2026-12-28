import BankDesignSystem

extension TransactionCategory {
    var icon: BankIcon {
        switch self {
        case .groceries: return .groceries
        case .food: return .food
        case .home: return .home
        case .transport: return .transport
        case .health: return .health
        case .subscriptions: return .subscriptions
        case .pix: return .transfer
        case .salary: return .salary
        case .other: return .tag
        }
    }
}
