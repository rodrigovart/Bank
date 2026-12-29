import Foundation

/// O que a tela de um lançamento precisa, lido de uma vez só.
struct TransactionDetail: Equatable {
    let transaction: Transaction
    /// Na ordem em que aparecem nas listas.
    let categories: [TransactionCategory]
    /// A categoria em que os próximos lançamentos deste lugar já entram.
    let placeCategoryID: String?
}

/// O que a pessoa mudou em um lançamento.
struct TransactionEdit: Equatable {
    /// O que fazer com "Usar sempre neste lugar".
    enum PlaceRule {
        /// Trocar a categoria de uma compra só não mexe na regra que o lugar já tinha.
        case keep
        case set
        case remove
    }

    let categoryID: String
    let countsInTotals: Bool
    let placeRule: PlaceRule
}

/// O nome de um lugar, para reconhecer o próximo lançamento dele.
enum TransactionPlace {
    /// O banco pode mandar "PADARIA  AURORA" em um dia e "Padaria Aurora" no outro. O resultado fica gravado no banco local.
    static func key(for title: String) -> String {
        title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
    }
}
