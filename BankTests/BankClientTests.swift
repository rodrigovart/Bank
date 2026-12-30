import BankCore
import BankNetwork
import XCTest
@testable import Bank

/// As respostas em `Fixtures` saíram do Bank-BFF: se o contrato daqui não bater com o de lá, a leitura falha.
final class BankClientTests: XCTestCase {
    private let id = UUID(uuid: (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16))

    // MARK: - Leitura

    func testReadsTheHome() async throws {
        let home = try await read("home", "GET /v1/home") { try await $0.home() }
        XCTAssertEqual(home.month, "2026-12")
        XCTAssertEqual(home.accountsTotalCents, 148_005)
        XCTAssertEqual(home.summary?.expenseCents, 206_016)
        XCTAssertEqual(home.summary?.spendingBySource.first { $0.source?.kind == .cash }?.amountCents, 4_500)
        XCTAssertEqual(home.banks?.map(\.state), [.connected, .connected])
        XCTAssertNotNil(home.banks?.first?.lastUpdatedAt)
        XCTAssertEqual(home.banks?.first?.cards.first?.nextBill?.dueDay, "2027-01-09")
        XCTAssertEqual(home.missing, [])
    }

    func testReadsTheBanks() async throws {
        let banks = try await read("banks", "GET /v1/banks") { try await $0.banks() }
        XCTAssertEqual(banks.banks.flatMap(\.accounts).map(\.balanceCents), [150_010, -2_005])
    }

    func testReadsTheStatement() async throws {
        let statement = try await read("statement", "GET /v1/statement?month=2026-12") {
            try await $0.statement(month: "2026-12")
        }
        let transactions = statement.days.flatMap(\.transactions)
        XCTAssertEqual(Set(transactions.map(\.purpose)), [.regular, .cardBill, .ownTransfer])
        XCTAssertEqual(Set(transactions.map(\.direction)), [.income, .expense])
        XCTAssertEqual(transactions.compactMap(\.installment), [.init(number: 1, total: 2)])
        // Uma parcela pode trazer um mês que ainda não chegou.
        XCTAssertEqual(statement.months.prefix(2), ["2027-01", "2026-12"])
    }

    func testReadsASearchWithoutPuttingTheTextInTheAddress() async throws {
        let server = try BFFServerStub(fixture: "search")
        let result = try await server.client().search("feira")
        XCTAssertEqual(result.days.flatMap(\.transactions).map(\.description), ["Feira"])
        XCTAssertFalse(result.hasMore)
        try assertSent(server, "POST /v1/statement/search", ["text": "feira"])
    }

    func testReadsATransactionAndWhatCanBeChosen() async throws {
        let detail = try await read("transaction", "GET /v1/transactions/\(id)") { [id] in try await $0.transaction(id: id) }
        XCTAssertTrue(detail.transaction.isManual)
        XCTAssertEqual(detail.placeCategoryId, "groceries")
        let options = try await read("entry-options", "GET /v1/entry-options") { try await $0.entryOptions() }
        XCTAssertEqual(options.sources.first?.kind, .cash)
        XCTAssertNil(options.sources.first?.id)
        XCTAssertEqual(options.placeRules, [.init(place: "feira", categoryId: "groceries")])
    }

    /// Um desenho novo no servidor não pode derrubar a tela, mas os de hoje precisam existir aqui.
    func testKnowsEveryCategorySymbolOfTheServer() async throws {
        let list = try await read("categories", "GET /v1/categories") { try await $0.categories() }
        XCTAssertEqual(list.categories.count, 15)
        XCTAssertEqual(list.categories.filter { CategorySymbol(rawValue: $0.symbol) == nil }.map(\.symbol), [])
        XCTAssertEqual(list.categories.first { $0.id == "groceries" }?.monthlyLimitCents, 5_000)
    }

    func testReadsTheRecurringBills() async throws {
        let bills = try await read("recurring-bills", "GET /v1/recurring-bills") { try await $0.recurringBills() }
        XCTAssertEqual(bills.paid.map(\.name), ["Aluguel"])
        XCTAssertNotNil(bills.paid.first?.payment)
        XCTAssertEqual(bills.pending.map(\.name), ["Plano de saúde"])
        XCTAssertEqual(bills.suggestion?.name, "Academia")
        XCTAssertEqual(bills.suggestion?.monthCount, 4)
    }

    func testReadsTheBudget() async throws {
        let budget = try await read("budget", "GET /v1/budget") { try await $0.budget() }
        XCTAssertEqual(budget.freeCents, -69_490)
        XCTAssertNil(budget.freePerDayCents)
        XCTAssertEqual(budget.nearLimit.map(\.category.id), ["groceries"])
        let category = try await read("budget-category", "GET /v1/budget/categories/health") {
            try await $0.budget(categoryID: "health")
        }
        XCTAssertEqual(category.line.pendingCents, 150_000)
        XCTAssertEqual(category.pendingBills.map(\.name), ["Plano de saúde"])
    }

    func testReadsTheYear() async throws {
        let year = try await read("year", "GET /v1/year") { try await $0.year() }
        XCTAssertEqual(year.months.count, 12)
        XCTAssertEqual(year.months.last?.month, "2026-12")
        XCTAssertNotNil(year.closed)
    }

    // MARK: - Mudanças

    func testPairsWithoutAKey() async throws {
        let server = BFFServerStub(status: 201, data: Data(#"{"token": "chave-nova"}"#.utf8))
        let pairing = try await server.client().pair(code: "ABCD", deviceName: "iPhone")
        XCTAssertEqual(pairing.token, "chave-nova")
        XCTAssertNil(server.requests.first?.value(forHTTPHeaderField: "Authorization"))
        try assertSent(server, "POST /v1/devices", ["code": "ABCD", "name": "iPhone"])
    }

    func testChangesCategories() async throws {
        let fields = BFF.CategoryFields(name: "Bichos", symbol: "pets", monthlyLimitCents: nil)
        let json: [String: Any] = ["name": "Bichos", "symbol": "pets", "monthlyLimitCents": NSNull()]
        try await assertSends("POST /v1/categories", json.merging(["id": id.uuidString]) { $1 }) { [id] in
            try await $0.addCategory(id: id, fields)
        }
        try await assertSends("PUT /v1/categories/rent", json) { try await $0.updateCategory(id: "rent", fields) }
        try await assertSends("DELETE /v1/categories/rent?moveTo=other", nil) {
            try await $0.deleteCategory(id: "rent", movingTo: "other")
        }
    }

    func testChangesTransactions() async throws {
        let fields = BFF.TransactionFields(
            description: "Feira", amountCents: 4_500, direction: .expense, categoryId: "groceries", accountId: nil,
            day: "2026-12-01", repeatsMonthly: false
        )
        try await assertSends("POST /v1/transactions", [
            "id": id.uuidString, "description": "Feira", "amountCents": 4_500, "direction": "out",
            "categoryId": "groceries", "accountId": NSNull(), "day": "2026-12-01", "repeatsMonthly": false,
        ]) { [id] in try await $0.addTransaction(id: id, fields) }
        try await assertSends("PUT /v1/transactions/\(id)/choices", [
            "categoryId": "health", "countsInTotals": true, "placeRule": "set",
        ]) { [id] in
            try await $0.updateTransaction(id: id, .init(categoryId: "health", countsInTotals: true, placeRule: .set))
        }
        try await assertSends("DELETE /v1/transactions/\(id)", nil) { [id] in try await $0.deleteTransaction(id: id) }
    }

    func testChangesRecurringBills() async throws {
        let fields = BFF.RecurringBillFields(
            name: "Aluguel", amountCents: 150_000, amountVaries: false, dayOfMonth: 5, categoryId: "rent", accountId: id
        )
        let json: [String: Any] = [
            "name": "Aluguel", "amountCents": 150_000, "amountVaries": false, "dayOfMonth": 5, "categoryId": "rent",
            "accountId": id.uuidString,
        ]
        try await assertSends("POST /v1/recurring-bills", json.merging(["id": id.uuidString]) { $1 }) { [id] in
            try await $0.addRecurringBill(id: id, fields)
        }
        try await assertSends("PUT /v1/recurring-bills/\(id)", json) { [id] in
            try await $0.updateRecurringBill(id: id, fields)
        }
        try await assertSends("PUT /v1/recurring-bills/\(id)/payment", ["isPaid": true]) { [id] in
            try await $0.setRecurringBill(id: id, isPaid: true)
        }
        try await assertSends("DELETE /v1/recurring-bills/\(id)", nil) { [id] in try await $0.deleteRecurringBill(id: id) }
        try await assertSends("POST /v1/recurring-bills/suggestion/dismissal", ["name": "Academia"]) {
            try await $0.dismissSuggestion(name: "Academia")
        }
    }

    // MARK: - Apoio

    private func read<Response>(
        _ fixture: String, _ expected: String, _ call: (BankClient) async throws -> Response
    ) async throws -> Response {
        let server = try BFFServerStub(fixture: fixture)
        let response = try await call(server.client())
        try assertSent(server, expected, nil)
        return response
    }

    private func assertSends(
        _ expected: String, _ body: [String: Any]?, line: UInt = #line, _ call: (BankClient) async throws -> Void
    ) async throws {
        let server = BFFServerStub()
        try await call(server.client())
        try assertSent(server, expected, body, line: line)
    }

    private func assertSent(_ server: BFFServerStub, _ expected: String, _ body: [String: Any]?, line: UInt = #line) throws {
        XCTAssertEqual(server.requests.count, 1, line: line)
        let request = try XCTUnwrap(server.requests.first, line: line)
        let address = request.url?.absoluteString.replacingOccurrences(of: "https://bff.exemplo", with: "") ?? ""
        XCTAssertEqual("\(request.httpMethod ?? "") \(address)", expected, line: line)
        let sent = try request.httpBody.map { try JSONSerialization.jsonObject(with: $0) as? NSDictionary }
        XCTAssertEqual(sent, body.map { $0 as NSDictionary }, line: line)
    }
}
