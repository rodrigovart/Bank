import Foundation

/// Um lançamento como o banco o informa. O que ele representa, como uma fatura paga, quem descobre é o app.
struct ImportedTransaction: Equatable {
    /// O identificador no banco. Recebido de novo na mesma conta, ele atualiza o lançamento em vez de criar outro.
    let externalID: String
    let title: String
    /// Sempre maior que zero: o sentido está em `kind`.
    let amount: Decimal
    let kind: TransactionKind
    let date: Date
    let source: TransactionSource
    var installment: Installment?
    var isPending = false
    /// Palpite para um lançamento novo. A regra que a pessoa criou para o lugar vale mais.
    var categoryID: String?

    /// Cada banco numera os seus lançamentos: o mesmo identificador em duas contas são dois lançamentos.
    struct Key: Hashable {
        let sourceID: UUID
        let externalID: String
    }

    var key: Key { Key(sourceID: source.id, externalID: externalID) }
}
