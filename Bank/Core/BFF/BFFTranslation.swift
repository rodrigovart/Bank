import BankCore
import BankNetwork
import Foundation

// Do que o servidor manda para os modelos das telas, e de volta.

extension BFF {
    /// O servidor conta os anos do jeito comum, mesmo que o iPhone use outro calendário.
    private static var calendar: Calendar { Calendar(identifier: .gregorian) }

    /// O começo do dia, no fuso do iPhone. Só o dia importa: o banco não informa a hora.
    static func date(fromDay day: String) throws -> Date {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        let components = DateComponents(year: parts.first, month: parts.dropFirst().first, day: parts.last)
        guard parts.count == 3, components.isValidDate(in: calendar), let date = calendar.date(from: components) else {
            throw FetchError.invalidResponse(field: "day")
        }
        return date
    }

    /// Em `AAAA-MM-DD`.
    static func text(forDay date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func month(from text: String) throws -> CalendarMonth {
        CalendarMonth(containing: try date(fromDay: text + "-01"))
    }

    /// Em `AAAA-MM`.
    static func text(for month: CalendarMonth) -> String {
        let parts = calendar.dateComponents([.year, .month], from: month.start)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }
}

extension MonthStatement {
    init(_ statement: BFF.Statement) throws {
        self.init(
            month: try BFF.month(from: statement.month),
            months: try statement.months.map(BFF.month),
            transactions: try statement.days.flatMap(\.transactions).map(Transaction.init),
            isIncomplete: !statement.missing.isEmpty
        )
    }
}

extension StatementSearch {
    init(_ result: BFF.SearchResult) throws {
        self.init(
            transactions: try result.days.flatMap(\.transactions).map(Transaction.init),
            hasMore: result.hasMore,
            isIncomplete: !result.missing.isEmpty
        )
    }
}

extension TransactionDetail {
    init(_ detail: BFF.TransactionDetail) throws {
        self.init(
            transaction: try Transaction(detail.transaction),
            categories: detail.categories.map { TransactionCategory($0) },
            placeCategoryID: detail.placeCategoryId
        )
    }
}

extension Transaction {
    init(_ transaction: BFF.Transaction) throws {
        let purpose = TransactionPurpose(transaction.purpose)
        self.init(
            id: transaction.id,
            title: transaction.description,
            category: transaction.category.map { TransactionCategory($0) } ?? .other,
            amount: Decimal(cents: transaction.amountCents),
            currency: transaction.currency,
            kind: transaction.direction == .income ? .income : .expense,
            date: try BFF.date(fromDay: transaction.day),
            source: transaction.source.flatMap(TransactionSource.init),
            purpose: purpose,
            installment: transaction.installment.map { Installment(number: $0.number, total: $0.total) },
            isPending: transaction.status == .pending,
            // O servidor já aplicou a escolha da pessoa: só resta uma escolha quando o resultado difere da regra.
            countsInTotalsChoice: transaction.countsInTotals == purpose.countsInTotals ? nil : transaction.countsInTotals,
            isManual: transaction.isManual,
            billID: transaction.recurringBillId
        )
    }
}

extension TransactionPurpose {
    init(_ purpose: BFF.Transaction.Purpose) {
        switch purpose {
        case .regular: self = .regular
        case .cardBill: self = .cardBill
        case .ownTransfer: self = .ownTransfer
        }
    }
}

extension TransactionCategory {
    init(_ category: BFF.Category, limitCents: Int? = nil) {
        // Um desenho que este app ainda não tem não pode esconder a categoria.
        self.init(
            id: category.id, name: category.name, symbol: CategorySymbol(rawValue: category.symbol) ?? .other,
            monthlyLimit: limitCents.map { Decimal(cents: $0) }
        )
    }
}

extension TransactionSource {
    /// `nil` se o servidor mandou uma conta sem dizer qual.
    init?(_ source: BFF.Source) {
        switch source.kind {
        case .cash: self = .cash
        case .account, .card:
            guard let id = source.id else { return nil }
            self.init(id: id, kind: source.kind == .card ? .card : .account, institution: source.bankName ?? source.name, fullName: source.name)
        }
    }
}

extension BFF.TransactionChoices {
    init(_ edit: TransactionEdit) {
        let placeRule: PlaceRule = switch edit.placeRule {
        case .keep: .keep
        case .set: .set
        case .remove: .remove
        }
        self.init(categoryId: edit.categoryID, countsInTotals: edit.countsInTotals, placeRule: placeRule)
    }
}

// MARK: - Início

extension MonthOverview {
    init(_ home: BFF.Home) throws {
        let month = try BFF.month(from: home.month)
        // Bancos sem o total contam como não lidos: um zero no lugar dele seria mentira.
        let banks = try home.banks.flatMap { banks in
            try home.accountsTotalCents.map { try BanksOverview(banks, totalCents: $0) }
        }
        self.init(
            month: month,
            summary: home.summary.map { StatementSummary($0, month: month) },
            banks: banks,
            // O que já tem um aviso próprio na tela não precisa de outro.
            isIncomplete: home.summary != nil && banks != nil && !home.missing.isEmpty
        )
    }
}

extension BanksOverview {
    init(_ banks: [BFF.Bank], totalCents: Int) throws {
        self.init(
            total: Decimal(cents: totalCents),
            accounts: banks.flatMap { bank in bank.accounts.map { AccountBalance($0, bank: bank) } },
            invoices: try banks.flatMap { bank in
                try bank.cards.compactMap { try CardInvoice($0, bank: bank) }
            },
            outdatedBanks: banks.filter { $0.state == .outdated || $0.state == .needsReconnection }.map(\.name)
        )
    }
}

extension AccountBalance {
    init(_ account: BFF.Bank.Account, bank: BFF.Bank) {
        self.init(
            id: account.id, bank: bank.name, name: account.name, amount: Decimal(cents: account.balanceCents),
            currency: account.currency
        )
    }
}

extension CardInvoice {
    /// `nil` sem nada a pagar.
    init?(_ card: BFF.Bank.Card, bank: BFF.Bank) throws {
        guard let bill = card.nextBill, bill.totalCents > 0 else { return nil }
        self.init(
            id: card.id, bank: bank.name, cardName: card.name, amount: Decimal(cents: bill.totalCents),
            currency: bill.currency, dueDate: try BFF.date(fromDay: bill.dueDay)
        )
    }
}

// MARK: - Bancos

extension ConnectedBanks {
    init(_ screen: BFF.Banks) throws {
        self.init(
            total: Decimal(cents: screen.accountsTotalCents),
            banks: try screen.banks.map(ConnectedBank.init),
            isIncomplete: !screen.missing.isEmpty
        )
    }
}

extension ConnectedBank {
    init(_ bank: BFF.Bank) throws {
        self.init(
            id: bank.id, name: bank.name, state: State(bank.state), updatedAt: bank.lastUpdatedAt,
            accounts: bank.accounts.map { AccountBalance($0, bank: bank) },
            cards: try bank.cards.map {
                CardStatus(
                    id: $0.id, name: $0.name, limit: $0.limitCents.map { Decimal(cents: $0) },
                    usedLimit: $0.usedLimitCents.map { Decimal(cents: $0) }, currency: $0.currency,
                    invoice: try CardInvoice($0, bank: bank)
                )
            }
        )
    }
}

extension ConnectedBank.State {
    init(_ state: BFF.Bank.State) {
        switch state {
        case .connected: self = .connected
        case .updating: self = .updating
        case .outdated: self = .outdated
        case .needsReconnection: self = .needsReconnection
        }
    }
}

// MARK: - Resumo do mês

extension StatementSummary {
    init(_ summary: BFF.Summary, month: CalendarMonth) {
        self.init(
            month: month,
            income: Decimal(cents: summary.incomeCents),
            expense: Decimal(cents: summary.expenseCents),
            spending: summary.spendingByCategory.map(CategorySpending.init),
            spendingBySource: SourceSpending.all(summary.spendingBySource),
            foreignCount: summary.foreignCount
        )
    }
}

extension CategorySpending {
    init(_ spending: BFF.Summary.CategorySpending) {
        self.init(category: TransactionCategory(spending.category), amount: Decimal(cents: spending.amountCents))
    }
}

extension SourceSpending {
    /// Duas contas com o mesmo nome viram uma linha só: iguais, pareceriam um erro.
    static func all(_ spending: [BFF.Summary.SourceSpending]) -> [SourceSpending] {
        Dictionary(grouping: spending) { $0.source?.name ?? unknownName }
            .map { name, items in
                SourceSpending(
                    name: name,
                    kind: items.first?.source.flatMap(TransactionSource.init)?.kind,
                    amount: Decimal(cents: items.reduce(0) { $0 + $1.amountCents })
                )
            }
            .sorted { ($0.amount, $1.name) > ($1.amount, $0.name) }
    }
}

// MARK: - Ano

extension YearOverview {
    init(_ year: BFF.Year) throws {
        self.init(
            months: try year.months.map {
                StatementSummary(
                    month: try BFF.month(from: $0.month),
                    income: Decimal(cents: $0.incomeCents),
                    expense: Decimal(cents: $0.expenseCents),
                    spending: $0.spendingByCategory.map(CategorySpending.init),
                    spendingBySource: SourceSpending.all($0.spendingBySource)
                )
            },
            isIncomplete: !year.missing.isEmpty
        )
    }
}

// MARK: - Orçamento

extension MonthBudget {
    init(_ budget: BFF.Budget) throws {
        self.init(
            month: try BFF.month(from: budget.month),
            nearLimit: budget.nearLimit.map(CategoryBudget.init),
            onTrack: budget.onTrack.map(CategoryBudget.init),
            withoutLimit: budget.withoutLimit.map(CategoryBudget.init),
            unused: budget.unused.map(CategoryBudget.init),
            limit: Decimal(cents: budget.limitCents),
            spent: Decimal(cents: budget.spentCents),
            pending: Decimal(cents: budget.pendingCents),
            freePerDay: budget.freePerDayCents.map { Decimal(cents: $0) },
            isIncomplete: !budget.missing.isEmpty
        )
    }
}

extension CategoryBudget {
    init(_ line: BFF.BudgetLine) {
        self.init(
            category: TransactionCategory(line.category, limitCents: line.limitCents),
            spent: Decimal(cents: line.spentCents),
            pending: Decimal(cents: line.pendingCents)
        )
    }
}

extension CategoryBudgetDetail {
    init(_ budget: BFF.CategoryBudget) throws {
        self.init(
            line: CategoryBudget(budget.line),
            transactions: try budget.transactions.map(Transaction.init),
            pendingBills: try budget.pendingBills.map(MonthBill.init)
        )
    }
}

extension MonthBill {
    init(_ bill: BFF.RecurringBill) throws {
        self.init(
            bill: RecurringBill(bill),
            dueDate: try BFF.date(fromDay: bill.dueDay),
            payment: try bill.payment.map {
                BillPayment(date: try BFF.date(fromDay: $0.day), amount: Decimal(cents: $0.amountCents), currency: $0.currency)
            }
        )
    }
}

extension RecurringBill {
    init(_ bill: BFF.RecurringBill) {
        self.init(
            id: bill.id, name: bill.name, amount: Decimal(cents: bill.amountCents), amountVaries: bill.amountVaries,
            dueDay: bill.dayOfMonth, category: TransactionCategory(bill.category),
            source: bill.source.flatMap(TransactionSource.init), currency: bill.currency
        )
    }
}

// MARK: - Contas fixas

extension BillsOverview {
    init(_ screen: BFF.RecurringBills) throws {
        self.init(
            bills: MonthBills(
                month: try BFF.month(from: screen.month),
                pending: try screen.pending.map(MonthBill.init),
                paid: try screen.paid.map(MonthBill.init)
            ),
            suggestion: screen.suggestion.map(BillSuggestion.init),
            // Sem a sugestão, não falta nada que a pessoa espere ver.
            isIncomplete: screen.missing.contains { $0 != "suggestion" }
        )
    }
}

extension BillSuggestion {
    init(_ suggestion: BFF.RecurringBills.Suggestion) {
        self.init(monthCount: suggestion.monthCount, bill: RecurringBill(
            id: UUID(), name: suggestion.name, amount: Decimal(cents: suggestion.amountCents),
            amountVaries: suggestion.amountVaries, dueDay: suggestion.dayOfMonth,
            category: TransactionCategory(suggestion.category),
            source: suggestion.source.flatMap(TransactionSource.init), currency: suggestion.currency
        ))
    }
}

extension BFF.RecurringBillFields {
    /// Confere aqui o que tem mensagem própria na tela. O resto quem confere é o servidor.
    init(_ bill: RecurringBill) throws {
        guard bill.amount.cents > 0 else { throw BankError.invalidAmount }
        // Sem isto, uma conta que saiu do app viraria dinheiro vivo: para o servidor, os dois são `null`.
        guard let source = bill.source else { throw BankError.sourceNotFound }
        self.init(
            name: try RecurringBill.validName(bill.name), amountCents: bill.amount.cents, amountVaries: bill.amountVaries,
            dayOfMonth: bill.dueDay, categoryId: bill.category.id, accountId: BFF.accountID(source.id)
        )
    }
}

// MARK: - Categorias e lançamento novo

extension BFF {
    /// O dinheiro vivo tem um `id` no app. No servidor, ele é a falta de conta.
    static func accountID(_ sourceID: UUID) -> UUID? {
        sourceID == TransactionSource.cash.id ? nil : sourceID
    }
}

extension TransactionCategory {
    init(_ item: BFF.Categories.Item) {
        self.init(BFF.Category(id: item.id, name: item.name, symbol: item.symbol), limitCents: item.monthlyLimitCents)
    }
}

extension BFF.CategoryFields {
    init(_ category: TransactionCategory) throws {
        self.init(
            name: try TransactionCategory.validName(category.name), symbol: category.symbol.rawValue,
            monthlyLimitCents: category.monthlyLimit.map(\.cents).flatMap { $0 > 0 ? $0 : nil }
        )
    }
}

extension NewTransactionOptions {
    init(_ options: BFF.EntryOptions) {
        self.init(
            categories: options.categories.map { TransactionCategory($0) },
            sources: options.sources.compactMap(TransactionSource.init),
            categoryIDsByPlace: Dictionary(
                options.placeRules.map { (TransactionPlace.key(for: $0.place), $0.categoryId) },
                uniquingKeysWith: { first, _ in first }
            )
        )
    }
}

extension BFF.TransactionFields {
    init(_ new: NewTransaction) throws {
        guard new.amount.cents > 0 else { throw BankError.invalidAmount }
        self.init(
            description: try NewTransaction.validTitle(new.title), amountCents: new.amount.cents,
            direction: new.kind == .income ? .income : .expense, categoryId: new.categoryID,
            accountId: BFF.accountID(new.sourceID), day: BFF.text(forDay: new.date), repeatsMonthly: new.repeatsMonthly
        )
    }
}
