import Foundation

/// Um lançamento que a pessoa faz à mão, como um gasto em dinheiro vivo.
struct NewTransaction: Equatable {
    static let maximumTitleLength = 60

    /// Quem lança escolhe: repetir o mesmo pedido depois de uma falha não grava duas vezes.
    var id = UUID()
    let title: String
    let amount: Decimal
    let kind: TransactionKind
    /// Só vale para gasto.
    let categoryID: String
    let sourceID: UUID
    let date: Date
    /// Vira também uma conta fixa. Só vale para gasto.
    var repeatsMonthly = false

    /// O nome sem espaços sobrando. Recusa o vazio e o comprido demais para as listas.
    static func validTitle(_ title: String) throws -> String {
        let title = title.withoutExtraSpaces
        if title.isEmpty { throw BankError.emptyTransactionTitle }
        if title.count > maximumTitleLength { throw BankError.longTransactionTitle }
        return title
    }
}

/// O que a tela de um lançamento novo oferece, lido de uma vez só.
struct NewTransactionOptions: Equatable {
    /// Na ordem em que aparecem nas listas.
    let categories: [TransactionCategory]
    /// O dinheiro vivo vem primeiro: é para ele que o lançamento à mão mais serve.
    let sources: [TransactionSource]
    /// "Usar sempre neste lugar": a categoria por `TransactionPlace.key(for:)`.
    let categoryIDsByPlace: [String: String]
}
