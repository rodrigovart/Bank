import BankDesignSystem
import SwiftUI

extension TransactionCategory {
    var systemImage: String {
        switch self {
        case .groceries: return "cart"
        case .food: return "fork.knife"
        case .home: return "house"
        case .transport: return "car"
        case .health: return "cross.case"
        case .subscriptions: return "play.rectangle"
        case .pix: return "arrow.left.arrow.right"
        case .salary: return "briefcase"
        case .other: return "tag"
        }
    }
}

/// Símbolo da categoria. É decorativo: o nome dela sempre aparece em texto.
struct CategoryIcon: View {
    let category: TransactionCategory

    @ScaledMetric(relativeTo: .subheadline) private var size = 40

    var body: some View {
        Image(systemName: category.systemImage)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.brandPrimary)
            .frame(width: size, height: size)
            .background(Color.brandPrimary.opacity(0.12), in: Circle())
            .accessibilityHidden(true)
    }
}
