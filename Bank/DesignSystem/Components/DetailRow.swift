import SwiftUI

/// Par de nome e valor. Com letras muito grandes, o valor vai para a linha de baixo.
struct DetailRow: View {
    let label: String
    let value: String
    var valueColor: Color = .primary

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.medium))

        layout {
            Text(label)
                .foregroundStyle(Color(.textSecondary))
            Text(value)
                .foregroundStyle(valueColor)
                .multilineTextAlignment(isStacked ? .leading : .trailing)
                .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
