import BankDesignSystem

extension TransactionSource {
    var icon: BankIcon {
        switch kind {
        case .account: .bank
        case .card: .card
        case .cash: .cash
        }
    }
}
