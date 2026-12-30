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
    /// O `id` da categoria. Até a 0.0.1 era o nome mostrado na tela: `CategoryRecord.idsByOldName` faz a troca.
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
    var countsInTotalsChoice: Bool?
    /// O identificador no banco, que só vale junto com `sourceID`. `nil` no que nasceu no app, como um Pix ou um lançamento à mão.
    var externalID: String?
    var isManual: Bool = false
    /// A conta fixa que este lançamento pagou.
    var billID: UUID?
    /// Nasceu de um toque em "paga": some quando a pessoa desmarca ou quando chega o lançamento de verdade.
    var isBillPlaceholder: Bool = false

    init(_ transaction: Transaction, externalID: String? = nil) {
        self.externalID = externalID
        id = transaction.id
        title = transaction.title
        category = transaction.category.id
        amountInCents = transaction.amount.cents
        kindRawValue = transaction.kind.rawValue
        date = transaction.date
        sourceID = transaction.source?.id
        purposeRawValue = transaction.purpose.rawValue
        installmentNumber = transaction.installment?.number
        installmentTotal = transaction.installment?.total
        isPending = transaction.isPending
        countsInTotalsChoice = transaction.countsInTotalsChoice
        isManual = transaction.isManual
        billID = transaction.billID
    }

    var countsInTotals: Bool {
        countsInTotalsChoice ?? (TransactionPurpose(rawValue: purposeRawValue) ?? .regular).countsInTotals
    }

    /// Sem o nome para dizer, só vale o que conta como gasto: uma transferência de mesmo valor não paga o aluguel.
    func couldPayBill(amountInCents: Int, sourceID: UUID?) -> Bool {
        billID == nil && installmentNumber == nil && countsInTotals
            && self.amountInCents == amountInCents && self.sourceID == sourceID
    }

    var importedKey: ImportedTransaction.Key? {
        guard let sourceID, let externalID else { return nil }
        return ImportedTransaction.Key(sourceID: sourceID, externalID: externalID)
    }

    /// O banco corrige o que é dele. A categoria e a escolha sobre as somas são da pessoa e ficam.
    func update(with imported: ImportedTransaction) {
        title = imported.title
        amountInCents = imported.amount.cents
        kindRawValue = imported.kind.rawValue
        date = imported.date
        installmentNumber = imported.installment?.number
        installmentTotal = imported.installment?.total
        isPending = imported.isPending
    }

    func model(source: TransactionSource?, category: TransactionCategory) -> Transaction {
        Transaction(
            id: id,
            title: title,
            category: category,
            amount: Decimal(cents: amountInCents),
            kind: TransactionKind(rawValue: kindRawValue) ?? .expense,
            date: date,
            source: source,
            purpose: TransactionPurpose(rawValue: purposeRawValue) ?? .regular,
            installment: installment,
            isPending: isPending,
            countsInTotalsChoice: countsInTotalsChoice,
            isManual: isManual,
            billID: billID
        )
    }

    private var installment: Installment? {
        guard let installmentNumber, let installmentTotal else { return nil }
        return Installment(number: installmentNumber, total: installmentTotal)
    }
}

@Model
final class CategoryRecord {
    @Attribute(.unique) var id: String
    var name: String
    var symbolRawValue: String
    /// A ordem em que aparece nas listas.
    var position: Int
    var monthlyLimitInCents: Int?

    init(_ category: TransactionCategory, position: Int) {
        id = category.id
        name = category.name
        symbolRawValue = category.symbol.rawValue
        self.position = position
        monthlyLimitInCents = category.monthlyLimit?.cents
    }

    func update(with category: TransactionCategory) {
        name = category.name
        symbolRawValue = category.symbol.rawValue
        monthlyLimitInCents = category.monthlyLimit?.cents
    }

    var model: TransactionCategory {
        TransactionCategory(
            id: id,
            name: name,
            symbol: CategorySymbol(rawValue: symbolRawValue) ?? .other,
            monthlyLimit: monthlyLimitInCents.map { Decimal(cents: $0) }
        )
    }

    /// O que cada nome gravado até a 0.0.1 virou. "Pix" e "Salário" não diziam para onde o dinheiro foi.
    static let idsByOldName = [
        "Mercado": TransactionCategory.groceries.id,
        "Alimentação": TransactionCategory.restaurants.id,
        "Casa": TransactionCategory.utilities.id,
        "Transporte": TransactionCategory.transport.id,
        "Saúde": TransactionCategory.health.id,
        "Assinaturas": TransactionCategory.subscriptions.id,
        "Pix": TransactionCategory.other.id,
        "Salário": TransactionCategory.other.id,
        "Outros": TransactionCategory.other.id,
    ]
}

/// "Usar sempre neste lugar": a categoria em que os próximos lançamentos de um lugar já entram.
@Model
final class PlaceRuleRecord {
    /// Vem de `TransactionPlace.key(for:)`.
    @Attribute(.unique) var place: String
    var categoryID: String

    init(place: String, categoryID: String) {
        self.place = place
        self.categoryID = categoryID
    }
}

@Model
final class BillRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var amountInCents: Int
    var amountVaries: Bool
    var dueDay: Int
    var categoryID: String
    /// `nil` só se a conta fixa foi gravada sem origem, o que o repositório recusa.
    var sourceID: UUID?

    init(_ bill: RecurringBill) {
        id = bill.id
        name = bill.name
        amountInCents = bill.amount.cents
        amountVaries = bill.amountVaries
        dueDay = bill.dueDay
        categoryID = bill.category.id
        sourceID = bill.source?.id
    }

    func update(with bill: RecurringBill) {
        name = bill.name
        amountInCents = bill.amount.cents
        amountVaries = bill.amountVaries
        dueDay = bill.dueDay
        categoryID = bill.category.id
        sourceID = bill.source?.id
    }

    /// Para reconhecer o lançamento que a pagou.
    var place: String { TransactionPlace.key(for: name) }

    func model(source: TransactionSource?, category: TransactionCategory) -> RecurringBill {
        RecurringBill(
            id: id,
            name: name,
            amount: Decimal(cents: amountInCents),
            amountVaries: amountVaries,
            dueDay: dueDay,
            category: category,
            source: source
        )
    }
}

/// Um gasto repetido que a pessoa disse não ser conta fixa.
@Model
final class DismissedBillRecord {
    /// Vem de `TransactionPlace.key(for:)`.
    @Attribute(.unique) var place: String

    init(place: String) {
        self.place = place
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
