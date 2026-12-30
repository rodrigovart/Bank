import BankCore
import BankNetwork
import BankTestSupport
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

    // MARK: - Categorias

    func testCategories() async throws {
        let repository = BFFRepository(client: try BFFServerStub(fixture: "categories").client())
        let categories = try await repository.fetchCategories()
        XCTAssertEqual(categories.first?.monthlyLimit, 50)
        XCTAssertNil(categories.last?.monthlyLimit)

        let deletion = try await repository.fetchDeletion(ofCategory: "health")
        XCTAssertEqual(deletion.transactionCount, 4)
        XCTAssertEqual(deletion.destinations, categories.filter { $0.id != "health" })
    }

    func testARepeatedNameBecomesTheErrorOfTheField() async throws {
        let lists = ["/v1/categories": try BFFServerStub.fixture("categories"), "/v1/recurring-bills": try BFFServerStub.fixture("recurring-bills")]
        let server = BFFServerStub { request in
            guard request.httpMethod == "GET", let list = lists[request.url?.path() ?? ""] else {
                return (409, Data(#"{"error": "Já existe."}"#.utf8))
            }
            return (200, list)
        }
        let repository = BFFRepository(client: try server.client())
        let category = TransactionCategory(id: UUID().uuidString, name: "Pets", symbol: .pets)
        let bill = RecurringBill.sample(source: .cash)
        await assertThrows(BankError.duplicateCategoryName) { try await repository.addCategory(category) }
        await assertThrows(BankError.duplicateCategoryName) { try await repository.updateCategory(category) }
        await assertThrows(BankError.duplicateBillName) { try await repository.addBill(bill) }
        await assertThrows(BankError.duplicateBillName) { try await repository.updateBill(bill) }
    }

    /// A primeira resposta se perdeu, e a pessoa mudou o valor antes de repetir: dizer "nome repetido" não ajudaria.
    func testWhatWasSavedWithOtherDataIsNotADuplicateName() async throws {
        let list = try BFFServerStub.fixture("recurring-bills")
        let server = BFFServerStub { request in
            request.httpMethod == "GET" ? (200, list) : (409, Data(#"{"error": "Já salvo com outros dados."}"#.utf8))
        }
        let repository = BFFRepository(client: try server.client())
        let saved = try await repository.fetchBillsOverview().bills.pending.first
        let bill = try XCTUnwrap(saved?.bill)
        do {
            try await repository.addBill(bill)
            XCTFail("Deveria falhar")
        } catch {
            XCTAssertEqual(error as? FetchError, .refused(status: 409, message: "Já salvo com outros dados."))
        }
    }

    func testACategorySavedWithOtherDataIsNotADuplicateName() async throws {
        let id = UUID()
        // O servidor devolve o `id` em minúsculas, e o Swift o escreve em maiúsculas.
        let list = String(decoding: try BFFServerStub.fixture("categories"), as: UTF8.self)
            .replacingOccurrences(of: #""id": "groceries""#, with: #""id": "\#(id.uuidString.lowercased())""#)
        let server = BFFServerStub { request in
            request.httpMethod == "GET" ? (200, Data(list.utf8)) : (409, Data(#"{"error": "Já salvo com outros dados."}"#.utf8))
        }
        let repository = BFFRepository(client: try server.client())
        do {
            try await repository.addCategory(TransactionCategory(id: id.uuidString, name: "Pets", symbol: .pets))
            XCTFail("Deveria falhar")
        } catch {
            XCTAssertEqual(error as? FetchError, .refused(status: 409, message: "Já salvo com outros dados."))
        }
    }

    // MARK: - Bancos

    func testBanks() async throws {
        let overview = try await BFFRepository(client: try BFFServerStub(fixture: "banks").client()).fetchBanks()
        XCTAssertEqual(overview.banks.map(\.name), ["banco-a", "banco-b"])
        XCTAssertEqual(overview.total, overview.banks.flatMap(\.accounts).reduce(0) { $0 + $1.amount })
        XCTAssertEqual(overview.invoicesTotal.cents, 35_026)
        XCTAssertFalse(overview.isIncomplete)
        let card = try XCTUnwrap(overview.banks.first?.cards.first)
        XCTAssertEqual(card.invoice?.dueDate, try BFF.date(fromDay: "2027-01-09"))
        XCTAssertEqual(try XCTUnwrap(card.usedLimitFraction), 0.18, accuracy: 0.0001)
        XCTAssertNil(overview.banks.last?.cards.first?.invoice)
    }

    func testABankThatStoppedAndABillThatWasNotRead() async throws {
        let server = BFFServerStub(status: 200, data: Data("""
        {"accountsTotalCents": 0, "missing": ["bills"], "banks": [
            {"id": "a", "name": "Banco A", "state": "needs_reconnection", "lastUpdatedAt": null, "accounts": [], "cards": [
                {"id": "10e49f4b-c010-4a84-a670-53c233fd261a", "name": "Cartão", "currency": "BRL", "limitCents": null,
                 "usedLimitCents": 100, "nextBill": null}]}]}
        """.utf8))
        let overview = try await BFFRepository(client: server.client()).fetchBanks()
        XCTAssertTrue(overview.isIncomplete)
        XCTAssertEqual(overview.banks.first?.state, .needsReconnection)
        XCTAssertNil(overview.banks.first?.cards.first?.usedLimitFraction, "Sem o limite, não há proporção")
    }

    /// O que já se sabe que está errado nem sai do aparelho.
    func testWhatIsInvalidIsNotSent() async throws {
        let server = BFFServerStub()
        let repository = BFFRepository(client: try server.client())
        let unnamed = TransactionCategory(id: "gifts", name: " ", symbol: .gifts)
        await assertThrows(BankError.emptyCategoryName) { try await repository.updateCategory(unnamed) }
        await assertThrows(BankError.invalidAmount) { try await repository.addTransaction(.sample("Feira", 0)) }
        let bill = RecurringBill.sample(source: nil)
        await assertThrows(BankError.sourceNotFound) { try await repository.addBill(bill) }
        XCTAssertEqual(server.requests.count, 0, "Sem a origem, o servidor entenderia dinheiro vivo")
    }

    // MARK: - Lançamento novo

    func testTheOptionsOfANewTransaction() async throws {
        let options = try await BFFRepository(client: try BFFServerStub(fixture: "entry-options").client())
            .fetchNewTransactionOptions()
        XCTAssertEqual(options.sources.first?.id, TransactionSource.cash.id)
        XCTAssertEqual(options.sources.map(\.name), ["Dinheiro", "banco-a", "banco-b", "Cartão banco-a", "Cartão banco-b"])
        XCTAssertEqual(options.categoryIDsByPlace[TransactionPlace.key(for: " FEIRA")], "groceries")
    }

    /// A corrente e a poupança do mesmo banco: iguais na lista, a pessoa escolheria no escuro.
    func testTwoAccountsOfABankHaveDifferentNames() {
        let source = TransactionSource(BFF.Source(id: UUID(), kind: .account, name: "Azul · Poupança", bankName: "Azul"))
        XCTAssertEqual(source?.name, "Azul · Poupança")
        XCTAssertEqual(source?.institution, "Azul")
    }

    func testAnExpenseInCashIsSentWithoutAnAccount() async throws {
        let server = BFFServerStub()
        let new = NewTransaction(
            title: " Feira ", amount: 45.5, kind: .expense, categoryID: "groceries", sourceID: TransactionSource.cash.id,
            date: try makeDate(2026, 12, 3)
        )
        try await BFFRepository(client: try server.client()).addTransaction(new)
        let body = try XCTUnwrap(server.requests.first?.httpBody)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? NSDictionary)
        XCTAssertEqual(json, [
            "id": new.id.uuidString, "description": "Feira", "amountCents": 4_550, "direction": "out",
            "categoryId": "groceries", "accountId": NSNull(), "day": "2026-12-03", "repeatsMonthly": false,
        ])
    }

    // MARK: - Contas fixas

    func testTheBillsHaveTheSameTotalsAsTheServer() async throws {
        let server = try BFFServerStub(fixture: "recurring-bills")
        let expected = try await server.client().recurringBills()
        let overview = try await BFFRepository(client: server.client()).fetchBillsOverview()
        XCTAssertEqual(overview.bills.pendingTotal.cents, expected.pendingTotalCents)
        XCTAssertEqual(overview.bills.total.cents, expected.totalCents)
        XCTAssertEqual(overview.bills.pending.map(\.bill.name), ["Plano de saúde"])
        XCTAssertEqual(overview.bills.paid.first?.payment?.date, try BFF.date(fromDay: "2026-12-30"))
        XCTAssertEqual(overview.suggestion?.bill.name, "Academia")
        XCTAssertEqual(overview.suggestion?.monthCount, 4)
        XCTAssertFalse(overview.isIncomplete)
    }

    /// Sem a sugestão, não falta nada que a pessoa espere ver. Sem os bancos ou as categorias, faltam nomes.
    func testOnlyTheMissingNamesAreTold() async throws {
        for (missing, isIncomplete) in [("suggestion", false), ("banks", true), ("categories", true)] {
            let server = BFFServerStub(status: 200, data: Data("""
            {"month": "2026-12", "pending": [], "paid": [], "pendingTotalCents": 0, "totalCents": 0, "suggestion": null,
             "missing": ["\(missing)"]}
            """.utf8))
            let overview = try await BFFRepository(client: server.client()).fetchBillsOverview()
            XCTAssertEqual(overview.isIncomplete, isIncomplete, missing)
        }
    }

    func testABillInAnotherCurrencyStaysOutOfTheTotals() {
        var foreign = RecurringBill.sample("Nuvem", 9)
        foreign.currency = "USD"
        let month = CalendarMonth(containing: Date())
        let items = [foreign, .sample("Luz", 100)].map { MonthBill(bill: $0, dueDate: month.start, payment: nil) }
        let bills = MonthBills(month: month, pending: items, paid: [])
        XCTAssertEqual(bills.pendingTotal, 100)
        XCTAssertEqual(bills.count, 2)
    }

    private func assertThrows(
        _ expected: BankError, line: UInt = #line, _ action: () async throws -> Void
    ) async {
        do {
            try await action()
            XCTFail("Deveria falhar", line: line)
        } catch {
            XCTAssertEqual(error as? BankError, expected, line: line)
        }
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
