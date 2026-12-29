import BankDesignSystem
import SwiftUI

/// De onde vem o gasto de uma categoria no mês.
struct CategoryBudgetView: View {
    /// Da tela de trás, que continua atualizando os dados.
    @ObservedObject var viewModel: BudgetViewModel
    let categoryID: String

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false

    var body: some View {
        ScrollView {
            if let line = viewModel.budget?.lines.first(where: { $0.id == categoryID }) {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    CategoryBudgetRow(line: line, isHidden: hidesAmounts).surfaceCard()
                    if !line.pendingBills.isEmpty { pending(line.pendingBills) }
                    if !line.transactions.isEmpty { transactions(line.transactions) }
                }
                .padding(Spacing.medium)
            } else {
                BankEmptyState("Nenhum gasto no mês", icon: .budget)
                    .containerRelativeFrame(.vertical)
            }
        }
        .appBackground()
        .navigationTitle("Gastos da categoria")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
    }

    private func pending(_ items: [MonthBill]) -> some View {
        BankCard("Contas fixas a pagar") {
            ForEach(items) { item in
                BankListRow(
                    item.bill.name,
                    subtitle: "Dia \(item.dueDate.dayAndMonth)",
                    icon: .recurring,
                    value: HiddenAmount.text(for: item.amount, isHidden: hidesAmounts)
                )
            }
        }
    }

    private func transactions(_ transactions: [Transaction]) -> some View {
        BankCard("Lançamentos") {
            ForEach(transactions) { transaction in
                BankListRow(
                    transaction.title,
                    subtitle: [transaction.date.dayTitle(), transaction.source?.name]
                        .compactMap { $0 }.joined(separator: "\u{00a0}· "),
                    badge: nil,
                    value: HiddenAmount.text(for: transaction.amount, isHidden: hidesAmounts)
                )
            }
        }
    }
}
