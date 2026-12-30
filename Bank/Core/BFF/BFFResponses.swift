import BankCore
import Foundation

/// O contrato com o Bank-BFF, campo a campo. Muda junto com `src/routes/schemas.ts` de lá.
///
/// Dinheiro vem em centavos inteiros. Dia (`2026-12-29`) e mês (`2026-12`) ficam em texto: não têm hora nem fuso.
/// Um campo opcional diz, no servidor, quando vem vazio. `missing` lista o que não pôde ser lido agora: a tela avisa,
/// e nunca mostra zero no lugar.
enum BFF {
    struct Pairing: Decodable, Equatable {
        /// A chave do aparelho. Só pode ser guardada no Keychain.
        let token: String
    }

    struct PairingCode: Decodable, Equatable {
        let code: String
        let expiresInSeconds: Int
    }

    // MARK: - Partes que se repetem

    struct Category: Decodable, Equatable {
        let id: String
        let name: String
        /// O nome do desenho. Fica em texto: um desenho que este app ainda não tem não pode derrubar a tela.
        let symbol: String
    }

    struct Source: Decodable, Equatable {
        enum Kind: String, Decodable { case account, card, cash }

        /// `nil` só no dinheiro vivo.
        let id: UUID?
        let kind: Kind
        /// Pronto para a tela, como "Cartão Nubank".
        let name: String
        let bankName: String?
    }

    struct Summary: Decodable, Equatable {
        struct CategorySpending: Decodable, Equatable {
            let category: Category
            let amountCents: Int
        }

        struct SourceSpending: Decodable, Equatable {
            let source: Source?
            let amountCents: Int
        }

        let incomeCents: Int
        let expenseCents: Int
        let balanceCents: Int
        let spendingByCategory: [CategorySpending]
        let spendingBySource: [SourceSpending]
        /// Lançamentos em outra moeda, que ficaram fora das somas.
        let foreignCount: Int
    }

    struct Transaction: Decodable, Equatable {
        enum Direction: String, Codable { case income = "in", expense = "out" }
        enum Status: String, Decodable { case posted, pending }

        enum Purpose: String, Decodable {
            case regular
            case cardBill = "card_bill"
            case ownTransfer = "own_transfer"
        }

        struct Installment: Decodable, Equatable {
            let number: Int
            let total: Int
        }

        let id: UUID
        let day: String
        let description: String
        /// Sempre positivo: o sentido está em `direction`.
        let amountCents: Int
        let currency: String
        let direction: Direction
        let status: Status
        let purpose: Purpose
        let installment: Installment?
        let billMonth: String?
        let source: Source?
        /// `nil` em entrada.
        let category: Category?
        let countsInTotals: Bool
        let recurringBillId: UUID?
        let isManual: Bool
    }

    struct Day: Decodable, Equatable {
        let day: String
        let transactions: [Transaction]
    }

    struct Bank: Decodable, Equatable {
        enum State: String, Decodable {
            case connected, updating, outdated
            /// Os dados são os da última leitura.
            case needsReconnection = "needs_reconnection"
        }

        struct Account: Decodable, Equatable {
            let id: UUID
            let name: String
            let currency: String
            let balanceCents: Int
        }

        struct Card: Decodable, Equatable {
            struct Bill: Decodable, Equatable {
                let dueDay: String
                let totalCents: Int
                let currency: String
            }

            let id: UUID
            let name: String
            let currency: String
            let limitCents: Int?
            /// Inclui parcelas futuras: não é o valor da fatura.
            let usedLimitCents: Int?
            /// A próxima fatura já fechada. Não diz se foi paga.
            let nextBill: Bill?
        }

        let id: String
        let name: String
        let state: State
        let lastUpdatedAt: Date?
        let accounts: [Account]
        let cards: [Card]
    }

    // MARK: - Telas

    struct Home: Decodable, Equatable {
        let month: String
        let summary: Summary?
        let accountsTotalCents: Int?
        let banks: [Bank]?
        let missing: [String]
    }

    struct Banks: Decodable, Equatable {
        let accountsTotalCents: Int
        let banks: [Bank]
        let missing: [String]
    }

    struct Statement: Decodable, Equatable {
        let month: String
        /// Os que dá para escolher, do mais novo ao mais antigo.
        let months: [String]
        let summary: Summary
        let days: [Day]
        let missing: [String]
    }

    struct SearchResult: Decodable, Equatable {
        let days: [Day]
        /// Há mais do que coube na resposta.
        let hasMore: Bool
        let missing: [String]
    }

    struct TransactionDetail: Decodable, Equatable {
        let transaction: Transaction
        let categories: [Category]
        /// A categoria em que os próximos deste lugar já entram.
        let placeCategoryId: String?
    }

    struct EntryOptions: Decodable, Equatable {
        struct PlaceRule: Decodable, Equatable {
            /// Sem acento, maiúscula nem espaço sobrando.
            let place: String
            let categoryId: String
        }

        let categories: [Category]
        /// O dinheiro vivo vem primeiro.
        let sources: [Source]
        let placeRules: [PlaceRule]
    }

    struct Categories: Decodable, Equatable {
        struct Item: Decodable, Equatable {
            let id: String
            let name: String
            let symbol: String
            let monthlyLimitCents: Int?
            let transactionCount: Int
        }

        let categories: [Item]
    }

    struct RecurringBill: Decodable, Equatable {
        struct Payment: Decodable, Equatable {
            let transactionId: UUID
            let day: String
            let amountCents: Int
            let currency: String
        }

        let id: UUID
        let name: String
        /// O valor esperado. Se varia, é o do último pagamento.
        let amountCents: Int
        let amountVaries: Bool
        let dayOfMonth: Int
        let currency: String
        let category: Category
        let source: Source?
        let dueDay: String
        /// Zero vence hoje. Negativo já venceu.
        let daysUntilDue: Int
        let payment: Payment?
    }

    struct RecurringBills: Decodable, Equatable {
        /// Um gasto que se repete e parece uma conta fixa.
        struct Suggestion: Decodable, Equatable {
            let name: String
            let amountCents: Int
            let amountVaries: Bool
            let dayOfMonth: Int
            let currency: String
            let category: Category
            let source: Source?
            /// Em quantos meses seguidos apareceu.
            let monthCount: Int
        }

        let month: String
        let pending: [RecurringBill]
        let paid: [RecurringBill]
        let pendingTotalCents: Int
        let totalCents: Int
        let suggestion: Suggestion?
        let missing: [String]
    }

    struct BudgetLine: Decodable, Equatable {
        let category: Category
        let limitCents: Int?
        let spentCents: Int
        /// Contas fixas ainda a pagar neste mês.
        let pendingCents: Int
    }

    /// As somas são só das categorias com limite.
    struct Budget: Decodable, Equatable {
        let month: String
        let lastDay: String
        let limitCents: Int
        let spentCents: Int
        let pendingCents: Int
        /// Negativo quando passou do orçamento.
        let freeCents: Int
        /// `nil` quando não sobrou nada.
        let freePerDayCents: Int?
        let nearLimit: [BudgetLine]
        let onTrack: [BudgetLine]
        let withoutLimit: [BudgetLine]
        let unused: [BudgetLine]
        let missing: [String]
    }

    struct CategoryBudget: Decodable, Equatable {
        let line: BudgetLine
        let transactions: [Transaction]
        let pendingBills: [RecurringBill]
    }

    struct Year: Decodable, Equatable {
        struct Month: Decodable, Equatable {
            let month: String
            let incomeCents: Int
            let expenseCents: Int
            let balanceCents: Int
            let spendingByCategory: [Summary.CategorySpending]
            let spendingBySource: [Summary.SourceSpending]
        }

        struct Closed: Decodable, Equatable {
            let count: Int
            let incomeCents: Int
            let expenseCents: Int
            let balanceCents: Int
            let averageBalanceCents: Int
            let averageExpenseCents: Int
        }

        struct CategoryAverage: Decodable, Equatable {
            let category: Category
            let averageExpenseCents: Int?
        }

        /// Doze, do mais antigo para o atual.
        let months: [Month]
        /// Os meses que já fecharam. `nil` enquanto não há nenhum.
        let closed: Closed?
        let categories: [CategoryAverage]
        let missing: [String]
    }
}
