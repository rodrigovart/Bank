import Foundation

/// O que a tela de um lançamento precisa, lido de uma vez só.
public struct TransactionDetail: Equatable, Sendable {
    public let transaction: Transaction
    /// Na ordem em que aparecem nas listas.
    public let categories: [TransactionCategory]
    /// A categoria em que os próximos lançamentos deste lugar já entram.
    public let placeCategoryID: String?

    public init(transaction: Transaction, categories: [TransactionCategory], placeCategoryID: String?) {
        self.transaction = transaction
        self.categories = categories
        self.placeCategoryID = placeCategoryID
    }
}

/// O que a pessoa mudou em um lançamento.
public struct TransactionEdit: Equatable, Sendable {
    /// O que fazer com "Usar sempre neste lugar".
    public enum PlaceRule: Sendable {
        /// Trocar a categoria de uma compra só não mexe na regra que o lugar já tinha.
        case keep
        case set
        case remove
    }

    public let categoryID: String
    public let countsInTotals: Bool
    public let placeRule: PlaceRule

    public init(categoryID: String, countsInTotals: Bool, placeRule: PlaceRule) {
        self.categoryID = categoryID
        self.countsInTotals = countsInTotals
        self.placeRule = placeRule
    }
}

/// O nome de um lugar, para reconhecer o próximo lançamento dele.
public enum TransactionPlace: Sendable {
    /// O banco pode mandar "PADARIA  AURORA" em um dia e "Padaria Aurora" no outro.
    public static func key(for title: String) -> String {
        title.withoutExtraSpaces.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }
}
