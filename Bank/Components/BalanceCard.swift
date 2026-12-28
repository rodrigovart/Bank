import BankDesignSystem
import SwiftUI

/// Saldo da conta em destaque, com opção de ocultar o valor.
struct BalanceCard: View {
    let account: Account
    @Binding var isHidden: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack {
                Text("Saldo em conta")
                    .font(.subheadline)
                Spacer()
                Button {
                    isHidden.toggle()
                } label: {
                    IconView(isHidden ? .hidden : .visible, size: 24)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(isHidden ? "Mostrar valores" : "Ocultar valores")
            }

            Text(isHidden ? HiddenAmount.text : account.formattedBalance)
                .font(.largeTitle.bold())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityLabel(isHidden ? HiddenAmount.accessibilityLabel : "Saldo de \(account.formattedBalance)")

            Text("Agência \(account.agency) · Conta \(account.number)")
                .font(.footnote)
                .padding(.top, Spacing.small)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color.cardGradientStart, Color.cardGradientEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        )
    }
}

enum HiddenAmount {
    static let text = "R$ ••••"
    static let accessibilityLabel = "Valor oculto"
}

#Preview {
    BalanceCard(account: SeedData.account, isHidden: .constant(false)).padding()
}
