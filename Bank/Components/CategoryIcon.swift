import BankDesignSystem
import SwiftUI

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

/// Símbolo da categoria. É decorativo: o nome dela sempre aparece em texto.
struct CategoryIcon: View {
    let category: TransactionCategory

    @ScaledMetric(relativeTo: .subheadline) private var size = 40

    var body: some View {
        IconView(category.icon, size: 20, relativeTo: .subheadline)
            .foregroundStyle(Color.brandPrimary)
            .frame(width: size, height: size)
            .background(Color.brandPrimary.opacity(0.12), in: Circle())
    }
}
