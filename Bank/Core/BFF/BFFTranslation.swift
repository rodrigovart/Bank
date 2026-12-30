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
    init(_ category: BFF.Category) {
        // Um desenho que este app ainda não tem não pode esconder a categoria.
        self.init(id: category.id, name: category.name, symbol: CategorySymbol(rawValue: category.symbol) ?? .other)
    }
}

extension TransactionSource {
    /// `nil` se o servidor mandou uma conta sem dizer qual.
    init?(_ source: BFF.Source) {
        switch source.kind {
        case .cash: self = .cash
        case .account, .card:
            guard let id = source.id else { return nil }
            self.init(id: id, kind: source.kind == .card ? .card : .account, institution: source.bankName ?? source.name)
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
