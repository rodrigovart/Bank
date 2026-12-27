import SwiftUI

/// Atalho redondo para uma jornada do banco.
struct QuickAction: View {
    let title: String
    let systemImage: String
    var isProminent = false
    let action: () -> Void

    @ScaledMetric(relativeTo: .title3) private var diameter = 56

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.small) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isProminent ? Color(.onBrandPrimary) : Color(.brandPrimary))
                    .frame(width: diameter, height: diameter)
                    .background(isProminent ? Color(.brandPrimary) : Color(.surface), in: Circle())
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    HStack {
        QuickAction(title: "Pix", systemImage: "arrow.left.arrow.right", isProminent: true) {}
        QuickAction(title: "Cartões", systemImage: "creditcard") {}
    }
    .padding()
    .background(Color(.appBackground))
}
