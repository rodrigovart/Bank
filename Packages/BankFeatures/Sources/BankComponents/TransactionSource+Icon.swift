import BankCore
import BankDesignSystem

extension TransactionSource {
    public var icon: BankIcon { kind.icon }
}

extension TransactionSource.Kind {
    public var icon: BankIcon {
        switch self {
        case .account: .bank
        case .card: .card
        case .cash: .cash
        }
    }
}
