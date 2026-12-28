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
                    .foregroundStyle(.white)
                    .textRole(.detail)
                Spacer()
                Button {
                    isHidden.toggle()
                } label: {
                    TappableIcon(isHidden ? "Mostrar valores" : "Ocultar valores", icon: isHidden ? .hidden : .visible)
                }
            }

            Text(isHidden ? HiddenAmount.text : account.formattedBalance)
                .textRole(.amount)
                .accessibilityLabel(isHidden ? HiddenAmount.accessibilityLabel : "Saldo de \(account.formattedBalance)")

            Text("Agência \(account.agency) · Conta \(account.number)")
                .foregroundStyle(.white)
                .textRole(.caption)
                .padding(.top, Spacing.small)
        }
        .gradientCard()
    }
}

enum HiddenAmount {
    static let text = "R$ ••••"
    static let accessibilityLabel = "Valor oculto"
}

#Preview {
    BalanceCard(account: SeedData.account, isHidden: .constant(false)).padding()
}
