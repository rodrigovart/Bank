import SwiftData
import XCTest
@testable import Bank

/// Abre, com o app de hoje, um banco gravado pela versão 0.0.1.
final class OldStoreTests: XCTestCase {
    func testAStoreFromBeforeSeveralAccountsStillOpens() async throws {
        let url = makeStoreURL()
        let purchase = UUID()
        try writeOldStore(at: url, transactions: [Old.TransactionRecord(id: purchase)])

        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        let account = try await repository.fetchAccount()
        let transactions = try await repository.fetchTransactions()
        let cards = try await repository.fetchCards()

        XCTAssertEqual(account.balance, Decimal(string: "123.45"))
        XCTAssertEqual(account.institution, "Bank")
        XCTAssertEqual(transactions.map(\.id), [purchase], "Os dados de quem já usa o app não podem ser trocados pelos fictícios")
        XCTAssertEqual(transactions.first?.source, account.source)
        XCTAssertEqual(transactions.first?.category, .groceries)
        XCTAssertEqual(transactions.first?.purpose, .regular)
        XCTAssertNil(transactions.first?.installment)
        XCTAssertEqual(transactions.first?.isPending, false)
        XCTAssertEqual(transactions.first?.isManual, false)
        XCTAssertEqual(cards.map(\.institution), ["Bank"])

        let edit = TransactionEdit(categoryID: "gifts", countsInTotals: false, placeRule: .set)
        try await repository.updateTransaction(id: purchase, with: edit)
        let detail = try await repository.fetchTransactionDetail(id: purchase)
        XCTAssertEqual(detail.transaction.category, .gifts)
        XCTAssertFalse(detail.transaction.countsInTotals)
        XCTAssertEqual(detail.placeCategoryID, "gifts")

        // O que o banco manda agora convive com o que foi gravado sem identificador.
        let imported = ImportedTransaction(externalID: "1", title: "Café", amount: 5, kind: .expense, date: Date(), source: account.source)
        for _ in 0..<2 { try await repository.importTransactions([imported]) }
        let withImported = try await repository.fetchTransactions()
        XCTAssertEqual(Set(withImported.map(\.title)), ["Compra", "Café"])
        XCTAssertEqual(withImported.count, 2)

        try await repository.addTransaction(NewTransaction(
            title: "Feira", amount: 45, kind: .expense, categoryID: "groceries", sourceID: TransactionSource.cash.id, date: Date()
        ))
        let manual = try await repository.fetchTransactions().first { $0.isManual }
        XCTAssertEqual(manual?.source, .cash)

        let noBills = try await repository.fetchBills()
        XCTAssertEqual(noBills, [], "Quem já usa o app não recebe contas de exemplo")
        let bill = RecurringBill.sample()
        try await repository.addBill(bill)
        try await repository.setBill(id: bill.id, isPaid: true)
        let paid = try await repository.fetchTransactions().first { $0.billID == bill.id }
        XCTAssertEqual(paid?.title, bill.name)

        let sent = try await repository.sendPix(to: .ana, amount: 23)
        let after = try await repository.fetchAccount()
        XCTAssertEqual(sent.source, account.source)
        XCTAssertEqual(after.balance, Decimal(string: "100.45"))
    }

    /// Até a 0.0.1, a transação guardava o nome da categoria mostrado na tela.
    func testOldCategoryNamesBecomeTheNewCategories() async throws {
        let expected: [String: TransactionCategory] = [
            "Mercado": .groceries, "Alimentação": .restaurants, "Casa": .utilities, "Transporte": .transport,
            "Saúde": .health, "Assinaturas": .subscriptions, "Pix": .other, "Salário": .other, "Outros": .other,
        ]
        let url = makeStoreURL()
        try writeOldStore(at: url, transactions: expected.keys.map { Old.TransactionRecord(id: UUID(), title: $0, category: $0) })

        // Na segunda abertura, as categorias já existem e nada é trocado de novo.
        for _ in 0..<2 {
            let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
            let transactions = try await repository.fetchTransactions()
            XCTAssertEqual(Dictionary(uniqueKeysWithValues: transactions.map { ($0.title, $0.category) }), expected)
        }
    }

    /// O detalhe pode ser a primeira leitura depois da atualização.
    func testTheDetailAloneAlreadyKnowsTheNewCategories() async throws {
        let url = makeStoreURL()
        let purchase = UUID()
        try writeOldStore(at: url, transactions: [Old.TransactionRecord(id: purchase)])
        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        let detail = try await repository.fetchTransactionDetail(id: purchase)
        XCTAssertEqual(detail.transaction.category, .groceries)
        XCTAssertEqual(detail.transaction.source?.institution, "Bank")
    }

    private func makeStoreURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        addTeardownBlock {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }
        return url
    }

    private func writeOldStore(at url: URL, transactions: [Old.TransactionRecord]) throws {
        let schema = Schema([Old.AccountRecord.self, Old.TransactionRecord.self, Old.CardRecord.self])
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = ModelContext(container)
        context.insert(Old.AccountRecord())
        transactions.forEach { context.insert($0) }
        context.insert(Old.CardRecord())
        try context.save()
    }
}

/// Os registros como eram na 0.0.1. O SwiftData usa só o nome da classe, sem o `Old`. Não acompanham o app: são o passado.
private enum Old {
    @Model
    final class AccountRecord {
        @Attribute(.unique) var id = UUID()
        var holderName = "Teste"
        var agency = "0001"
        var number = "1-0"
        var balanceInCents = 12_345
        var creditLimitInCents = 0

        init() {}
    }

    @Model
    final class TransactionRecord {
        @Attribute(.unique) var id: UUID
        var title = "Compra"
        var category = "Mercado"
        var amountInCents = 1_000
        var kindRawValue = "Saída"
        var date = Date()

        init(id: UUID, title: String = "Compra", category: String = "Mercado") {
            self.id = id
            self.title = title
            self.category = category
        }
    }

    @Model
    final class CardRecord {
        @Attribute(.unique) var id = UUID()
        var typeRawValue = "Físico"
        var lastDigits = "0000"
        var holderName = "TESTE"
        var invoiceInCents = 0
        var availableLimitInCents = 0
        var isBlocked = false

        init() {}
    }
}
