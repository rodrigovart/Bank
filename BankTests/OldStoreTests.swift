import SwiftData
import XCTest
@testable import Bank

/// Abre, com o app de hoje, um banco gravado pela versão 0.0.1.
final class OldStoreTests: XCTestCase {
    func testAStoreFromBeforeSeveralAccountsStillOpens() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        defer {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(atPath: url.path + suffix)
            }
        }
        let purchase = UUID()
        try writeOldStore(at: url, purchase: purchase)

        let repository = SwiftDataBankRepository(modelContainer: try BankStore.makeContainer(url: url))
        let account = try await repository.fetchAccount()
        let transactions = try await repository.fetchTransactions()
        let cards = try await repository.fetchCards()

        XCTAssertEqual(account.balance, Decimal(string: "123.45"))
        XCTAssertEqual(account.institution, "Bank")
        XCTAssertEqual(transactions.map(\.id), [purchase], "Os dados de quem já usa o app não podem ser trocados pelos fictícios")
        XCTAssertEqual(transactions.first?.source, account.source)
        XCTAssertEqual(transactions.first?.purpose, .regular)
        XCTAssertNil(transactions.first?.installment)
        XCTAssertEqual(transactions.first?.isPending, false)
        XCTAssertEqual(cards.map(\.institution), ["Bank"])

        let sent = try await repository.sendPix(to: .ana, amount: 23)
        let after = try await repository.fetchAccount()
        XCTAssertEqual(sent.source, account.source)
        XCTAssertEqual(after.balance, Decimal(string: "100.45"))
    }

    private func writeOldStore(at url: URL, purchase: UUID) throws {
        let schema = Schema([Old.AccountRecord.self, Old.TransactionRecord.self, Old.CardRecord.self])
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = ModelContext(container)
        context.insert(Old.AccountRecord())
        context.insert(Old.TransactionRecord(id: purchase))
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

        init(id: UUID) {
            self.id = id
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
