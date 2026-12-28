import BankDesignSystem
import SwiftUI

/// Saldo da conta em destaque, com opção de ocultar o valor.
struct BalanceCard: View {
    let account: Account
    let isHidden: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            HStack {
                BankText("Saldo em conta", .detail, color: .white)
                Spacer()
                HideAmountsButton()
            }

            BankText(isHidden ? HiddenAmount.text : account.formattedBalance, .amount)
                .accessibilityLabel(isHidden ? HiddenAmount.accessibilityLabel : "Saldo de \(account.formattedBalance)")

            BankText("Agência \(account.agency) · Conta \(account.number)", .caption, color: .white)
                .padding(.top, Spacing.small)
        }
        .gradientCard()
    }
}

#Preview {
    BalanceCard(account: SeedData.account, isHidden: false).padding()
}
