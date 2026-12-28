import SwiftUI

/// Botão da ação principal de uma tela.
public struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(isEnabled ? Color.onBrandPrimary : Color.textSecondary)
            .background(
                isEnabled ? Color.brandPrimary : Color.textSecondary.opacity(0.2),
                in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

public extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

#Preview {
    VStack {
        Button("Continuar") {}
        Button("Continuar") {}.disabled(true)
    }
    .buttonStyle(.primary)
    .padding()
}
