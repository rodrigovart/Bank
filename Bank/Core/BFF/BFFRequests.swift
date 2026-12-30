import BankCore
import Foundation

/// O que o app manda. Muda junto com `src/routes/inputs.ts` do Bank-BFF, que exige todos os campos.
extension BFF {
    struct PairingRequest: Encodable {
        let code: String
        let name: String
    }

    struct SearchRequest: Encodable {
        let text: String
    }

    struct CategoryFields: Encodable, Equatable {
        let name: String
        let symbol: String
        /// `nil` é sem limite.
        @ExplicitNull var monthlyLimitCents: Int?
    }

    struct TransactionFields: Encodable, Equatable {
        let description: String
        let amountCents: Int
        let direction: Transaction.Direction
        let categoryId: String
        /// `nil` é dinheiro vivo.
        @ExplicitNull var accountId: UUID?
        /// Em `AAAA-MM-DD`.
        let day: String
        /// Vira também uma conta fixa.
        let repeatsMonthly: Bool
    }

    struct TransactionChoices: Encodable, Equatable {
        /// O que fazer com "Usar sempre neste lugar".
        enum PlaceRule: String, Encodable { case keep, set, remove }

        let categoryId: String
        let countsInTotals: Bool
        let placeRule: PlaceRule
    }

    struct RecurringBillFields: Encodable, Equatable {
        let name: String
        let amountCents: Int
        let amountVaries: Bool
        /// De 1 a 31.
        let dayOfMonth: Int
        let categoryId: String
        /// `nil` é dinheiro vivo.
        @ExplicitNull var accountId: UUID?
    }

    struct PaymentRequest: Encodable {
        let isPaid: Bool
    }

    struct DismissalRequest: Encodable {
        let name: String
    }

    /// Os mesmos campos de uma mudança, mais o `id`, no mesmo nível do JSON.
    struct Creation<Fields: Encodable & Sendable>: Encodable, Sendable {
        let id: UUID
        let fields: Fields

        private enum CodingKeys: CodingKey { case id }

        func encode(to encoder: any Encoder) throws {
            try fields.encode(to: encoder)
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
        }
    }

    /// Manda `null` quando não há valor. Sem isto, o Swift esconde o campo, e o servidor recusa o pedido.
    @propertyWrapper
    struct ExplicitNull<Value: Encodable & Equatable & Sendable>: Encodable, Equatable, Sendable {
        var wrappedValue: Value?

        init(wrappedValue: Value?) { self.wrappedValue = wrappedValue }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(wrappedValue)
        }
    }
}
