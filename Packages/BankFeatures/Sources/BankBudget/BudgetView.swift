import BankComponents
import BankCore
import BankDesignSystem
import SwiftUI

/// Quanto ainda dá para gastar no mês, no total e em cada categoria.
public struct BudgetView<Limits: View>: View {
    private let repository: any BudgetRepository
    private let limits: () -> Limits
    @StateObject private var viewModel: BudgetViewModel
    @AppStorage(HiddenAmount.storageKey) private var hidesAmounts = false
    @State private var isEditingLimits = false
    @State private var notice: BankNotice?

    /// - Parameter limits: a tela em que a pessoa define o limite de cada categoria. É de outro módulo.
    public init(repository: any BudgetRepository, @ViewBuilder limits: @escaping () -> Limits) {
        self.repository = repository
        self.limits = limits
        _viewModel = StateObject(wrappedValue: BudgetViewModel(repository: repository))
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let budget = viewModel.budget {
                    content(budget)
                } else if let error = viewModel.errorMessage {
                    BankErrorState(message: error) { await viewModel.load() }
                } else {
                    BankLoadingState()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .appBackground()
            .notice($notice)
            .navigationTitle("Orçamento")
            .toolbar {
                Button { isEditingLimits = true } label: { BankTappableIcon("Editar limites", icon: .settings) }
            }
            .navigationDestination(isPresented: $isEditingLimits) { limits() }
            .navigationDestination(for: String.self) { categoryID in
                CategoryBudgetView(viewModel: CategoryBudgetViewModel(id: categoryID, repository: repository))
            }
            .task { await viewModel.observe() }
            .task { await viewModel.observeDays() }
        }
    }

    private func content(_ budget: MonthBudget) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.large) {
                if budget.limit > 0 {
                    summary(budget)
                } else {
                    BankEmptyState(
                        "Nenhum limite definido",
                        icon: .budget,
                        message: "Diga quanto quer gastar por mês em cada categoria, e o app mostra quanto ainda dá para gastar."
                    )
                    Button("Definir limites") { isEditingLimits = true }.buttonStyle(.primary)
                }
                if budget.isIncomplete {
                    BankIconNote("As contas fixas não puderam ser lidas agora, e não estão na conta. Puxe para atualizar.", icon: .offline)
                }
                section("Perto do limite ou acima", budget.nearLimit)
                section("No ritmo", budget.onTrack)
                section("Sem limite", budget.withoutLimit)
                section("Sem gastos neste mês", budget.unused)
            }
            .padding(Spacing.medium)
        }
        .refreshable {
            await viewModel.load()
            // O que já foi lido continua na tela.
            if let error = viewModel.errorMessage { notice = BankNotice(.failure, error) }
        }
    }

    private func summary(_ budget: MonthBudget) -> some View {
        let isOver = budget.free < 0
        return BankBalanceCard(
            isOver ? "Acima do orçamento em \(budget.month.name())" : "Livre para gastar até \(budget.month.lastDay.dayAndMonth)",
            value: text(abs(budget.free)),
            isHidden: $hidesAmounts
        ) {
            if let perDay = budget.freePerDay { BankText("Cerca de \(text(perDay)) por dia", .detail, color: .white) }
            // A barra mostraria a proporção de um valor oculto.
            if !hidesAmounts { BankProgressBar("Orçamento usado", fraction: budget.spentFraction) }
            BankText("Gastou \(text(budget.spent)) de \(text(budget.limit))", .caption, color: .white)
            if budget.pending > 0 {
                BankText("Já separa \(text(budget.pending)) de contas fixas a pagar", .caption, color: .white)
            }
        }
    }

    @ViewBuilder private func section(_ title: String, _ lines: [CategoryBudget]) -> some View {
        if !lines.isEmpty {
            BankCard(title) {
                ForEach(lines) { line in
                    NavigationLink(value: line.id) { CategoryBudgetRow(line: line, isHidden: hidesAmounts) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func text(_ amount: Decimal) -> String {
        HiddenAmount.text(for: amount, isHidden: hidesAmounts)
    }
}

struct CategoryBudgetRow: View {
    let line: CategoryBudget
    let isHidden: Bool

    var body: some View {
        BankBudgetRow(
            line.category.name,
            badge: .icon(line.category.icon),
            value: text(line.spent),
            fraction: line.usedFraction,
            limit: line.category.monthlyLimit.map { "de \(text($0))" } ?? "Sem limite por mês",
            status: status,
            isOver: line.isOver,
            note: line.pending > 0 ? "\(text(line.pending)) ainda a pagar" : nil
        )
    }

    private var status: String? {
        guard let remaining = line.remaining else { return nil }
        if remaining < 0 { return "\(text(-remaining)) acima" }
        return remaining == 0 ? "no limite" : "restam \(text(remaining))"
    }

    private func text(_ amount: Decimal) -> String {
        HiddenAmount.text(for: amount, isHidden: isHidden)
    }
}
