import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

struct CategoryBudgetView: View {
    @StateObject var viewModel: CategoryBudgetViewModel

    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var notice: BankNotice?

    var body: some View {
        ScrollView {
            if let detail = viewModel.detail {
                VStack(alignment: .leading, spacing: Spacing.large) {
                    CategoryBudgetRow(line: detail.line, isHidden: hidesAmounts).surfaceCard()
                    if !detail.pendingBills.isEmpty { pending(detail.pendingBills) }
                    if !detail.transactions.isEmpty { transactions(detail.transactions) }
                }
                .padding(Spacing.medium)
            } else if let error = viewModel.errorMessage {
                BankErrorState(message: error) { await viewModel.load() }
                    .containerRelativeFrame(.vertical)
            } else {
                BankLoadingState()
                    .containerRelativeFrame(.vertical)
            }
        }
        .refreshable {
            await viewModel.load()
            // Com algo na tela, a falha vira um aviso. Sem nada, quem mostra o erro é ela.
            if viewModel.detail != nil, let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
        }
        .appBackground()
        .notice($notice)
        .navigationTitle("Gastos da categoria")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BankVisibilityToggle(isHidden: $hidesAmounts) }
        .task { await viewModel.observe() }
    }

    private func pending(_ items: [MonthBill]) -> some View {
        BankCard("Contas fixas a pagar") {
            ForEach(items) { item in
                BankListRow(
                    item.bill.name,
                    subtitle: "Dia \(item.dueDate.dayAndMonth)",
                    icon: .recurring,
                    value: HiddenAmount.text(for: item.amount, currency: item.currency, isHidden: hidesAmounts)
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
