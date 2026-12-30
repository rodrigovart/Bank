import Foundation

/// Um lançamento que a pessoa faz à mão, como um gasto em dinheiro vivo.
public struct NewTransaction: Equatable, Sendable {
    public static let maximumTitleLength = 60

    /// Quem lança escolhe: repetir o mesmo pedido depois de uma falha não grava duas vezes.
    public var id = UUID()
    public let title: String
    public let amount: Decimal
    public let kind: TransactionKind
    /// Só vale para gasto.
    public let categoryID: String
    public let sourceID: UUID
    public let date: Date
    /// Vira também uma conta fixa. Só vale para gasto.
    public var repeatsMonthly = false

    public init(
        id: UUID = UUID(), title: String, amount: Decimal, kind: TransactionKind, categoryID: String, sourceID: UUID,
        date: Date, repeatsMonthly: Bool = false
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.kind = kind
        self.categoryID = categoryID
        self.sourceID = sourceID
        self.date = date
        self.repeatsMonthly = repeatsMonthly
    }

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    public static func validTitle(_ title: String) throws -> String {
        let title = title.withoutExtraSpaces
        if title.isEmpty { throw BankError.emptyTransactionTitle }
        if title.count > maximumTitleLength { throw BankError.longTransactionTitle }
        return title
    }
}

/// O que a tela de um lançamento novo oferece, lido de uma vez só.
public struct NewTransactionOptions: Equatable, Sendable {
    /// Na ordem em que aparecem nas listas.
    public let categories: [TransactionCategory]
    /// O dinheiro vivo vem primeiro: é para ele que o lançamento à mão mais serve.
    public let sources: [TransactionSource]
    /// "Usar sempre neste lugar": a categoria por `TransactionPlace.key(for:)`.
    public let categoryIDsByPlace: [String: String]

    public init(categories: [TransactionCategory], sources: [TransactionSource], categoryIDsByPlace: [String: String]) {
        self.categories = categories
        self.sources = sources
        self.categoryIDsByPlace = categoryIDsByPlace
    }
}
