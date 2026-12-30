import BankNetwork
import XCTest
@testable import Bank

/// As respostas são as gravadas do Bank-BFF. O que se confere aqui é a tradução para os modelos das telas.
@MainActor
final class BFFRepositoryTests: XCTestCase {
    func testTheStatementHasTheSameTotalsAsTheServer() async throws {
        let server = try BFFServerStub(fixture: "statement")
        let month = try BFF.month(from: "2026-12")
        let statement = try await BFFRepository(client: server.client()).fetchStatement(of: month)
        XCTAssertEqual(server.requests.first?.url?.query(), "month=2026-12")
        XCTAssertEqual(statement.month, month)
        XCTAssertEqual(statement.months.map(BFF.text), ["2027-01", "2026-12", "2026-11", "2026-10", "2026-09"])
        XCTAssertFalse(statement.isIncomplete)

        // O app soma de novo quando a pessoa filtra por banco: as duas contas têm de dar o mesmo resultado.
        let summary = StatementSummary(transactions: statement.transactions, month: month)
        let expected = try await server.client().statement(month: "2026-12").summary
        XCTAssertEqual(summary.income.cents, expected.incomeCents)
        XCTAssertEqual(summary.expense.cents, expected.expenseCents)
        XCTAssertEqual(summary.spending.map(\.id), expected.spendingByCategory.map(\.category.id))
        XCTAssertEqual(summary.spending.map(\.amount.cents), expected.spendingByCategory.map(\.amountCents))
        XCTAssertEqual(summary.spendingBySource.map(\.name), expected.spendingBySource.compactMap(\.source?.name))
        XCTAssertEqual(summary.spendingBySource.map(\.amount.cents), expected.spendingBySource.map(\.amountCents))
    }

    func testEachTransactionBecomesWhatTheScreenShows() async throws {
        let month = try BFF.month(from: "2026-12")
        let repository = BFFRepository(client: try BFFServerStub(fixture: "statement").client())
        let transactions = try await repository.fetchStatement(of: month).transactions
        func find(_ title: String) throws -> Transaction { try XCTUnwrap(transactions.first { $0.title == title }) }

        let rent = try find("Aluguel")
        XCTAssertEqual(rent.amount, 1500)
        XCTAssertEqual(rent.category.symbol, .housing)
        XCTAssertEqual(Calendar.current.dateComponents([.year, .month, .day], from: rent.date), DateComponents(year: 2026, month: 12, day: 30))
        XCTAssertEqual(try find("Loja parcelada").installment, Installment(number: 1, total: 2))
        XCTAssertEqual(try find("Loja parcelada").source?.name, "Cartão banco-a")
        XCTAssertEqual(try find("Feira").source, .cash)
        XCTAssertEqual(try find("Boleto 0231").label, "Fatura do cartão")
        XCTAssertEqual(try find("Pix recebido").label, "Entre suas contas")
        XCTAssertEqual(try find("Salário").kind, .income)
        XCTAssertNil(try find("Aluguel").countsInTotalsChoice)
    }

    /// Um desenho novo, uma conta sem nome e uma compra em dólar não podem derrubar a lista.
    func testWhatTheAppDoesNotKnowStillAppears() async throws {
        let server = BFFServerStub(status: 200, data: Data("""
        {"hasMore": true, "missing": ["banks"], "days": [{"day": "2026-12-01", "transactions": [{
            "id": "57851AF7-138d-4b1f-9fad-a2ecfe7efb1f", "day": "2026-12-01", "description": "Hotel", "amountCents": 1050,
            "currency": "USD", "direction": "out", "status": "pending", "purpose": "regular", "installment": null,
            "billMonth": null, "source": null, "category": {"id": "x", "name": "Viagem", "symbol": "foguete"},
            "countsInTotals": false, "recurringBillId": null, "isManual": false}]}]}
        """.utf8))
        let found = try await BFFRepository(client: server.client()).searchTransactions(String(repeating: "a", count: 300))
        XCTAssertTrue(found.hasMore)
        XCTAssertTrue(found.isIncomplete)
        let hotel = try XCTUnwrap(found.transactions.first)
        XCTAssertEqual(hotel.category.symbol, .other)
        XCTAssertNil(hotel.source)
        XCTAssertTrue(hotel.isPending)
        XCTAssertTrue(hotel.isForeign)
        XCTAssertEqual(hotel.countsInTotalsChoice, false)
        // O servidor recusa um texto maior.
        let body = try XCTUnwrap(server.requests.first?.httpBody)
        XCTAssertEqual(try JSONDecoder().decode([String: String].self, from: body)["text"]?.count, 100)
    }

    // MARK: - Início, ano e orçamento

    func testHome() async throws {
        let server = try BFFServerStub(fixture: "home")
        let expected = try await server.client().home()
        let home = try await BFFRepository(client: server.client()).fetchHome()
        XCTAssertEqual(BFF.text(for: home.month), "2026-12")
        XCTAssertEqual(home.summary?.balance.cents, expected.summary?.balanceCents)
        XCTAssertEqual(home.summary?.spending.first?.category.name, "Aluguel")
        let banks = try XCTUnwrap(home.banks)
        XCTAssertEqual(banks.total.cents, expected.accountsTotalCents)
        XCTAssertEqual(banks.accounts.first, AccountBalance(
            id: try XCTUnwrap(expected.banks?.first?.accounts.first?.id), bank: "banco-a", name: "Conta A", amount: Decimal(cents: 150_010)
        ))
        XCTAssertEqual(banks.accounts.reduce(0) { $0 + $1.amount }, banks.total)
        XCTAssertEqual(banks.invoices.first?.amount.cents, 35_026)
        XCTAssertEqual(banks.invoices.first?.dueDate, try BFF.date(fromDay: "2027-01-09"))
        XCTAssertFalse(home.isIncomplete)
    }

    /// Sem ler os lançamentos, "R$ 0,00" seria mentira.
    func testWhatCouldNotBeReadIsNotZero() async throws {
        let server = BFFServerStub(status: 200, data: Data("""
        {"month": "2026-12", "summary": null, "accountsTotalCents": 100, "missing": ["transactions"], "banks": [
            {"id": "a", "name": "Banco A", "state": "needs_reconnection", "lastUpdatedAt": null, "accounts": [], "cards": []},
            {"id": "b", "name": "Banco B", "state": "connected", "lastUpdatedAt": null, "accounts": [], "cards": []}]}
        """.utf8))
        let home = try await BFFRepository(client: server.client()).fetchHome()
        XCTAssertNil(home.summary)
        XCTAssertEqual(home.banks?.outdatedBanks, ["Banco A"])
        XCTAssertFalse(home.isIncomplete, "O cartão do saldo já avisa")
    }

    func testBanksWithoutTheTotalCountAsNotRead() async throws {
        let server = BFFServerStub(status: 200, data: Data("""
        {"month": "2026-12", "summary": null, "accountsTotalCents": null, "missing": [], "banks": [
            {"id": "a", "name": "Banco A", "state": "connected", "lastUpdatedAt": null, "accounts": [], "cards": []}]}
        """.utf8))
        let home = try await BFFRepository(client: server.client()).fetchHome()
        XCTAssertNil(home.banks)
    }

    /// O app refaz as médias quando a pessoa filtra por categoria: precisam bater com as do servidor.
    func testTheYearHasTheSameAveragesAsTheServer() async throws {
        let server = try BFFServerStub(fixture: "year")
        let expected = try await server.client().year()
        let year = try await BFFRepository(client: server.client()).fetchYear()
        XCTAssertEqual(year.months.map { BFF.text(for: $0.month) }, expected.months.map(\.month))
        XCTAssertEqual(year.months.map(\.balance.cents), expected.months.map(\.balanceCents))
        let closed = try XCTUnwrap(expected.closed)
        XCTAssertEqual(year.closedMonths.count, closed.count)
        XCTAssertEqual(year.closedBalance.cents, closed.balanceCents)
        XCTAssertEqual(year.averageBalance?.cents, closed.averageBalanceCents)
        XCTAssertEqual(year.averageExpense(in: nil)?.cents, closed.averageExpenseCents)
        XCTAssertEqual(year.categories.map(\.id), expected.categories.map(\.category.id))
        XCTAssertEqual(
            year.categories.map { year.averageExpense(in: $0.id)?.cents }, expected.categories.map(\.averageExpenseCents)
        )
    }

    /// Dois cartões do mesmo banco têm o mesmo nome: duas linhas iguais pareceriam um erro.
    func testCardsOfTheSameBankBecomeOneLine() {
        let card = { (cents: Int) in
            BFF.Summary.SourceSpending(
                source: BFF.Source(id: UUID(), kind: .card, name: "Cartão Azul", bankName: "Azul"), amountCents: cents
            )
        }
        let spending = SourceSpending.all([card(300), .init(source: nil, amountCents: 400), card(200)])
        XCTAssertEqual(spending.map(\.name), ["Cartão Azul", "Conta removida"])
        XCTAssertEqual(spending.map(\.amount), [5, 4])
        XCTAssertEqual(spending.first?.kind, .card)
    }

    func testBudget() async throws {
        let server = try BFFServerStub(fixture: "budget")
        let expected = try await server.client().budget()
        let budget = try await BFFRepository(client: server.client()).fetchBudget()
        XCTAssertEqual(budget.free.cents, expected.freeCents)
        XCTAssertNil(budget.freePerDay)
        XCTAssertEqual(budget.nearLimit.map(\.id), ["groceries"])
        XCTAssertEqual(budget.nearLimit.first?.category.monthlyLimit, 50)
        XCTAssertEqual(budget.nearLimit.first?.usedFraction, 0.9)
        XCTAssertEqual(budget.withoutLimit.map(\.id), ["rent", "other"])
    }

    func testCategoryBudget() async throws {
        let server = try BFFServerStub(fixture: "budget-category")
        let detail = try await BFFRepository(client: server.client()).fetchCategoryBudget(id: "health")
        XCTAssertEqual(server.requests.first?.url?.path(), "/v1/budget/categories/health")
        XCTAssertEqual(detail.line.pending, 1_500)
        XCTAssertEqual(detail.transactions.map(\.title), ["Academia"])
        let bill = try XCTUnwrap(detail.pendingBills.first)
        XCTAssertEqual(bill.bill.name, "Plano de saúde")
        XCTAssertEqual(bill.dueDate, try BFF.date(fromDay: "2026-12-31"))
        XCTAssertFalse(bill.isPaid)
    }

    func testAnImpossibleDayIsAnError() {
        for day in ["2026-02-30", "2026-13-01", "ontem", "", "2026-12"] {
            XCTAssertThrowsError(try BFF.date(fromDay: day), day)
        }
    }

    func testTheDetailBringsTheCategoriesAndTheRule() async throws {
        let detail = try await BFFRepository(client: try BFFServerStub(fixture: "transaction").client())
            .fetchTransactionDetail(id: UUID())
        XCTAssertEqual(detail.transaction.title, "Feira")
        XCTAssertTrue(detail.transaction.isManual)
        XCTAssertEqual(detail.categories.count, 15)
        XCTAssertEqual(detail.placeCategoryID, "groceries")
    }

    func testAChangeIsSentAndTheScreensAreTold() async throws {
        let server = BFFServerStub()
        let repository = BFFRepository(client: try server.client())
        var changes = repository.changes().makeAsyncIterator()
        let id = UUID()
        try await repository.updateTransaction(
            id: id, with: TransactionEdit(categoryID: "health", countsInTotals: false, placeRule: .remove)
        )
        await changes.next()
        let request = try XCTUnwrap(server.requests.first)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path(), "/v1/transactions/\(id)/choices")
        let body = try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? NSDictionary
        XCTAssertEqual(body, ["categoryId": "health", "countsInTotals": false, "placeRule": "remove"])
    }

    /// Se a conexão cai no meio, a mudança pode ter sido gravada: as telas precisam ler de novo.
    func testAFailedChangeAlsoTellsTheScreens() async throws {
        let repository = BFFRepository(client: try BFFServerStub(status: 503).client())
        var changes = repository.changes().makeAsyncIterator()
        do {
            try await repository.deleteTransaction(id: UUID())
            XCTFail("O servidor não atendeu")
        } catch {
            XCTAssertEqual(error as? FetchError, .unavailable(message: nil))
        }
        await changes.next()
    }
}
