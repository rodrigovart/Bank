import Foundation
import SwiftData

// Registros do SwiftData. Ficam restritos à camada de persistência:
// o resto do app só conhece as structs de `Core/Models`.
// Valores são guardados em centavos para não perder precisão no SQLite.
//
// Uma propriedade nova precisa de valor padrão ou ser opcional: sem isso, o banco de quem já usa o app não abre.

@Model
final class AccountRecord {
    @Attribute(.unique) var id: UUID
    var holderName: String
    var agency: String
    var number: String
    var balanceInCents: Int
    var creditLimitInCents: Int
    var institution: String = "Bank"
    /// A conta do próprio Bank, de onde sai o Pix. Antes das várias contas, só ela existia.
    var isMain: Bool = true

    init(_ account: Account, isMain: Bool) {
        id = account.id
        institution = account.institution
        self.isMain = isMain
        holderName = account.holderName
        agency = account.agency
        number = account.number
        balanceInCents = account.balance.cents
        creditLimitInCents = account.creditLimit.cents
    }

    var model: Account {
        Account(
            id: id,
            institution: institution,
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
    /// A conta ou o cartão. `nil` nas transações gravadas antes das várias contas: todas eram da conta principal.
    var sourceID: UUID?
    var purposeRawValue: String = "regular"
    var installmentNumber: Int?
    var installmentTotal: Int?
    var isPending: Bool = false

    init(_ transaction: Transaction) {
        id = transaction.id
        title = transaction.title
        category = transaction.category.rawValue
        amountInCents = transaction.amount.cents
        kindRawValue = transaction.kind.rawValue
        date = transaction.date
        sourceID = transaction.source?.id
        purposeRawValue = transaction.purpose.rawValue
        installmentNumber = transaction.installment?.number
        installmentTotal = transaction.installment?.total
        isPending = transaction.isPending
    }

    func model(source: TransactionSource?) -> Transaction {
        Transaction(
            id: id,
            title: title,
            category: TransactionCategory(rawValue: category) ?? .other,
            amount: Decimal(cents: amountInCents),
            kind: TransactionKind(rawValue: kindRawValue) ?? .expense,
            date: date,
            source: source,
            purpose: TransactionPurpose(rawValue: purposeRawValue) ?? .regular,
            installment: installment,
            isPending: isPending
        )
    }

    private var installment: Installment? {
        guard let installmentNumber, let installmentTotal else { return nil }
        return Installment(number: installmentNumber, total: installmentTotal)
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
    var institution: String = "Bank"

    init(_ card: PaymentCard) {
        id = card.id
        institution = card.institution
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
            institution: institution,
            type: CardType(rawValue: typeRawValue) ?? .virtual,
            lastDigits: lastDigits,
            holderName: holderName,
            invoiceAmount: Decimal(cents: invoiceInCents),
            availableLimit: Decimal(cents: availableLimitInCents),
            isBlocked: isBlocked
        )
    }
}
