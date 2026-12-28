import Foundation
import SwiftData

// Registros do SwiftData. Ficam restritos à camada de persistência:
// o resto do app só conhece as structs de `Core/Models`.
// Valores são guardados em centavos para não perder precisão no SQLite.

@Model
final class AccountRecord {
    @Attribute(.unique) var id: UUID
    var holderName: String
    var agency: String
    var number: String
    var balanceInCents: Int
    var creditLimitInCents: Int

    init(_ account: Account) {
        id = account.id
        holderName = account.holderName
        agency = account.agency
        number = account.number
        balanceInCents = account.balance.cents
        creditLimitInCents = account.creditLimit.cents
    }

    var model: Account {
        Account(
            id: id,
            holderName: holderName,
            agency: agency,
            number: number,
            balance: Decimal(cents: balanceInCents),
            creditLimit: Decimal(cents: creditLimitInCents)
        )
    }
}

@Model
final class TransactionRecord {
    @Attribute(.unique) var id: UUID
    var title: String
    var category: String
    var amountInCents: Int
    var kindRawValue: String
    var date: Date

    init(_ transaction: Transaction) {
        id = transaction.id
        title = transaction.title
        category = transaction.category.rawValue
        amountInCents = transaction.amount.cents
        kindRawValue = transaction.kind.rawValue
        date = transaction.date
    }

    var model: Transaction {
        Transaction(
            id: id,
            title: title,
            category: TransactionCategory(rawValue: category) ?? .other,
            amount: Decimal(cents: amountInCents),
            kind: TransactionKind(rawValue: kindRawValue) ?? .expense,
            date: date
        )
    }
}

@Model
final class CardRecord {
    @Attribute(.unique) var id: UUID
    var typeRawValue: String
    var lastDigits: String
    var holderName: String
    var invoiceInCents: Int
    var availableLimitInCents: Int
    var isBlocked: Bool

    init(_ card: PaymentCard) {
        id = card.id
        typeRawValue = card.type.rawValue
        lastDigits = card.lastDigits
        holderName = card.holderName
        invoiceInCents = card.invoiceAmount.cents
        availableLimitInCents = card.availableLimit.cents
        isBlocked = card.isBlocked
    }

    var model: PaymentCard {
        PaymentCard(
            id: id,
            type: CardType(rawValue: typeRawValue) ?? .virtual,
            lastDigits: lastDigits,
            holderName: holderName,
            invoiceAmount: Decimal(cents: invoiceInCents),
            availableLimit: Decimal(cents: availableLimitInCents),
            isBlocked: isBlocked
        )
    }
}
