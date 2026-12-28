import BankDesignSystem
import SwiftUI

/// Saldo da conta em destaque, com opção de ocultar o valor.
struct BalanceCard: View {
    let account: Account
    let isHidden: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack {
                Text("Saldo em conta")
                    .foregroundStyle(.white)
                    .textRole(.detail)
                Spacer()
                HideAmountsButton()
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

#Preview {
    BalanceCard(account: SeedData.account, isHidden: false).padding()
}
