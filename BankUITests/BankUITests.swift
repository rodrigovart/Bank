import XCTest

/// Percorre o app como um usuário, com dados em memória e sem atraso artificial.
final class BankUITests: UITestCase {
    func testEveryTabOpensItsScreen() {
        XCTAssertTrue(balance.waitForExistence(timeout: 10))
        capture("inicio")

        for (tab, title) in [
            ("Extrato", "Extrato"), ("Orçamento", "Orçamento"), ("Cartões", "Cartões"), ("Crédito", "Crédito"),
        ] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "A aba \(tab) não abriu")
            capture(tab)
        }
    }

    func testTheMonthLeadsToTheBillsAndTheSpending() {
        let investments = app.buttons["Investimentos, Em desenvolvimento"]
        scroll(to: investments)
        investments.tap()
        XCTAssertTrue(app.staticTexts["Em desenvolvimento"].waitForExistence(timeout: 5))
        capture("investimentos")
        app.buttons["Entendi"].tap()
        XCTAssertTrue(app.buttons["Entendi"].waitForNonExistence(timeout: 5))

        let everything = app.buttons["Ver tudo"]
        scroll(to: everything)
        capture("inicio-fim")
        everything.tap()
        XCTAssertTrue(app.navigationBars["Gastos do mês"].waitForExistence(timeout: 5))
        app.navigationBars["Gastos do mês"].buttons.firstMatch.tap()

        let bills = app.buttons["Ver faturas"]
        XCTAssertTrue(bills.waitForExistence(timeout: 5))
        bills.tap()
        XCTAssertTrue(app.navigationBars["Cartões"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Cartões"].isSelected)
    }

    func testABillCanBeCreatedPaidAndDeleted() {
        let before = balance.label
        openBills()
        capture("contas-fixas")
        app.buttons["Nova conta fixa"].tap()
        let save = app.buttons["Salvar"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(app.staticTexts["Dê um nome para a conta fixa."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Informe um valor maior que zero."].exists)
        let amount = app.textFields["Valor"]
        amount.tap()
        amount.typeText("42000")
        let name = app.textFields["Nome"]
        name.tap()
        // A quebra de linha fecha o teclado, que cobriria o resto em um iPhone pequeno.
        name.typeText("Condomínio\n")
        capture("nova-conta-fixa")
        let day = app.buttons["Dia 5"]
        scrollAboveSave(day)
        day.tap()
        XCTAssertTrue(day.isSelected)
        capture("nova-conta-fixa-dia")
        save.tap()

        XCTAssertTrue(app.buttons["Conta fixa salva"].waitForExistence(timeout: 5))
        let check = app.buttons["Condomínio paga"]
        scroll(to: check)
        XCTAssertFalse(check.isSelected)
        check.tap()
        // A linha muda de lugar: passa para as pagas.
        let paid = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Condomínio, Paga dia'")).firstMatch
        scroll(to: paid)
        capture("contas-fixas-pagas")
        app.navigationBars["Contas fixas"].buttons.firstMatch.tap()
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        let changed = expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: balance)
        wait(for: [changed], timeout: 5)

        openBills()
        scroll(to: paid)
        paid.tap()
        let delete = app.buttons["Apagar conta fixa"]
        XCTAssertTrue(app.navigationBars["Editar conta fixa"].waitForExistence(timeout: 5))
        scrollAboveSave(delete)
        delete.tap()
        XCTAssertTrue(app.buttons["Cancelar"].waitForExistence(timeout: 5))
        app.buttons["Apagar"].tap()
        XCTAssertTrue(app.navigationBars["Contas fixas"].waitForExistence(timeout: 5))
        XCTAssertTrue(paid.waitForNonExistence(timeout: 5))
    }

    func testARepeatedExpenseCanBecomeABill() {
        openBills()
        let add = app.buttons["Adicionar"]
        XCTAssertTrue(add.exists)
        add.tap()
        XCTAssertTrue(app.buttons["Conta fixa adicionada"].waitForExistence(timeout: 5))
        XCTAssertTrue(add.waitForNonExistence(timeout: 5))
        scroll(to: app.buttons["Armazenamento na nuvem paga"])
    }

    func testTheBudgetLeadsToTheCategoryAndToTheLimits() {
        open(tab: "Orçamento")
        XCTAssertTrue(app.staticTexts["No ritmo"].waitForExistence(timeout: 5))
        capture("orcamento-inicio")
        // "Restaurante" tem a compra de uma hora atrás: no dia 1, as de ontem já são do mês anterior.
        let line = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Restaurante, '")).firstMatch
        scroll(to: line)
        capture("orcamento")
        line.tap()
        XCTAssertTrue(app.navigationBars["Gastos da categoria"].waitForExistence(timeout: 5))
        let purchase = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Padaria'")).firstMatch
        XCTAssertTrue(purchase.waitForExistence(timeout: 5))
        capture("orcamento-categoria")
        app.navigationBars["Gastos da categoria"].buttons.firstMatch.tap()
        app.buttons["Editar limites"].tap()
        XCTAssertTrue(app.navigationBars["Categorias"].waitForExistence(timeout: 5))
    }

    func testACashExpenseCanBeAddedAndDeleted() {
        let before = balance.label
        app.buttons["Lançar"].tap()
        let save = app.buttons["Salvar lançamento"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(app.staticTexts["Informe um valor maior que zero."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Dê um nome para o lançamento."].exists)
        capture("novo-lancamento-erros")

        let amount = app.textFields["Valor"]
        amount.tap()
        amount.typeText("4500")
        let name = app.textFields["Nome"]
        name.tap()
        // A quebra de linha fecha o teclado, que cobriria o resto em um iPhone pequeno.
        name.typeText("Feira do bairro\n")
        app.buttons["Mercado"].tap()
        XCTAssertTrue(app.buttons["Mercado"].isSelected)
        capture("novo-lancamento")
        let cash = app.buttons["Dinheiro"]
        scroll(to: cash)
        XCTAssertTrue(cash.isSelected)
        capture("novo-lancamento-fim")
        save.tap()

        XCTAssertTrue(app.buttons["Lançamento salvo"].waitForExistence(timeout: 5))
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        let changed = expectation(for: NSPredicate(format: "label != %@", before), evaluatedWith: balance)
        wait(for: [changed], timeout: 5)

        openStatement()
        openTransaction("Feira do bairro, Mercado, Dinheiro, Saída de R$\u{00a0}45,00")
        let delete = app.buttons["Apagar lançamento"]
        scrollAboveSave(delete)
        capture("lancamento-a-mao")
        delete.tap()
        XCTAssertTrue(app.buttons["Cancelar"].waitForExistence(timeout: 5))
        capture("apagar-lancamento")
        app.buttons["Apagar"].tap()
        XCTAssertTrue(app.buttons["Lançamento apagado"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Mês"].tap()
        let restored = expectation(for: NSPredicate(format: "label == %@", before), evaluatedWith: balance)
        wait(for: [restored], timeout: 5)
    }

    func testIncomeCanBeAddedFromTheStatement() {
        openStatement()
        app.buttons["Novo lançamento"].tap()
        let income = app.buttons["Entrada"]
        XCTAssertTrue(income.waitForExistence(timeout: 5))
        income.tap()
        XCTAssertTrue(app.buttons["Mercado"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Cartão Bank"].exists)
        let amount = app.textFields["Valor"]
        amount.tap()
        amount.typeText("20000")
        let name = app.textFields["Nome"]
        name.tap()
        name.typeText("Bico\n")
        capture("nova-entrada")
        app.buttons["Salvar lançamento"].tap()
        let row = app.buttons["Bico, Entrada, Dinheiro, Entrada de R$\u{00a0}200,00"]
        XCTAssertTrue(app.navigationBars["Extrato"].waitForExistence(timeout: 5))
        scroll(to: row)
    }

    func testBalanceCanBeHiddenAndShown() {
        let label = balance.label
        let balance = app.staticTexts[label]

        app.buttons["Ocultar valores"].tap()
        XCTAssertTrue(app.staticTexts["Saldo do mês, Valor oculto"].waitForExistence(timeout: 5))
        XCTAssertFalse(balance.exists)
        capture("oculto")

        app.buttons["Mostrar valores"].tap()
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
    }

    func testHiddenAmountsStayHiddenInEveryScreen() {
        app.buttons["Ocultar valores"].tap()
        XCTAssertTrue(app.staticTexts["Saldo do mês, Valor oculto"].waitForExistence(timeout: 5))
        assertNoAmount("Mês")

        app.tabBars.buttons["Cartões"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Fatura atual, Valor oculto"].waitForExistence(timeout: 10))
        assertNoAmount("Cartões")

        app.tabBars.buttons["Extrato"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Entradas, Valor oculto"].waitForExistence(timeout: 10))
        assertNoAmount("Extrato")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Padaria'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Lançamento"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Valor oculto"].waitForExistence(timeout: 5))
        assertNoAmount("Lançamento")
        app.navigationBars["Lançamento"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Extrato"].waitForExistence(timeout: 5))
        app.buttons["Gastos do mês"].tap()
        // A de uma hora atrás: no dia 1, as compras de ontem já são do mês anterior.
        XCTAssertTrue(app.descendants(matching: .any)["Restaurante, Valor oculto"].waitForExistence(timeout: 5))
        assertNoAmount("Gastos")

        open(tab: "Orçamento")
        XCTAssertTrue(app.buttons["Mostrar valores"].waitForExistence(timeout: 5))
        assertNoAmount("Orçamento")
        app.tabBars.buttons["Mês"].tap()
        openBills()
        assertNoAmount("Contas fixas")
        app.navigationBars["Contas fixas"].buttons.firstMatch.tap()
        openYear()
        assertNoAmount("Ano")
    }

    /// Todo valor formatado tem vírgula e centavos. "R$ ••••" não tem.
    private func assertNoAmount(_ screen: String) {
        capture("oculto-\(screen)")
        let amounts = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", ".*R\\$.*[0-9],[0-9]{2}.*"))
        XCTAssertEqual(amounts.count, 0, "\(screen) ainda mostra \(amounts.firstMatch.exists ? amounts.firstMatch.label : "")")
    }

    func testPixUpdatesBalanceAndStatement() {
        app.buttons["Pix"].firstMatch.tap()
        let key = app.textFields["Chave Pix"]
        XCTAssertTrue(key.waitForExistence(timeout: 10))
        key.tap()
        key.typeText("ana@email.com")
        capture("pix-chave")
        app.buttons["Continuar"].firstMatch.tap()

        let amount = app.textFields["Valor"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText("123456")
        capture("pix-valor")
        app.buttons["Revisar"].tap()

        XCTAssertTrue(app.navigationBars["Revisão"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Você vai enviar, R$\u{00a0}1.234,56"].exists)
        capture("pix-revisao")
        app.buttons["Enviar Pix"].tap()

        XCTAssertTrue(app.staticTexts["Pix enviado"].waitForExistence(timeout: 5))
        capture("pix-comprovante")
        app.buttons["Concluir"].tap()

        XCTAssertTrue(app.descendants(matching: .any)["Bank, Agência 0001, conta 123456-7, R$\u{00a0}11.246,34"].waitForExistence(timeout: 5), "O saldo não foi atualizado")
        // O saldo já existe atrás da folha que está fechando, e um toque antes disso não chega à aba.
        XCTAssertTrue(app.buttons["Concluir"].waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Extrato"].tap()
        let entry = app.descendants(matching: .any)["Pix enviado — Ana Martins, Despesas eventuais, Bank, Saída de R$\u{00a0}1.234,56"]
        XCTAssertTrue(app.navigationBars["Extrato"].waitForExistence(timeout: 5))
        // Em telas baixas, a lista começa abaixo da parte visível.
        for _ in 0..<3 where !entry.waitForExistence(timeout: 2) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(entry.exists, "O Pix não entrou no extrato")
    }

    func testSpendingByCategoryOpensFromStatement() {
        openStatement()
        let link = app.buttons["Gastos do mês"]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        XCTAssertTrue(app.navigationBars["Gastos do mês"].waitForExistence(timeout: 5))
        capture("gastos")

        app.buttons["Conta e cartão"].tap()
        // A de uma hora atrás: no dia 1, as compras de ontem já são do mês anterior.
        XCTAssertTrue(app.descendants(matching: .any)["Cartão Bank"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["Restaurante"].exists)
        capture("gastos-por-conta")
    }

    func testTheYearComparesMonthsAndCategories() {
        openYear()
        capture("ano")
        let month = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Mês: ")).firstMatch
        scroll(to: month)
        let current = month.label
        month.tap()
        XCTAssertTrue(app.staticTexts["Qual mês?"].waitForExistence(timeout: 5))
        let earlier = monthName(monthsAgo: 1)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", earlier)).allElementsBoundByIndex
            .first { $0.isHittable }?.tap()
        XCTAssertTrue(app.staticTexts["Qual mês?"].waitForNonExistence(timeout: 5))
        XCTAssertNotEqual(month.label, current)

        let everything = app.buttons["Ver tudo"]
        scroll(to: everything)
        capture("ano-fim")
        everything.tap()
        XCTAssertTrue(app.navigationBars["Gastos do mês"].waitForExistence(timeout: 5))
        app.navigationBars["Gastos do mês"].buttons.firstMatch.tap()

        XCTAssertTrue(app.navigationBars["Últimos 12 meses"].waitForExistence(timeout: 5))
        let rent = app.buttons["Aluguel"]
        for _ in 0..<6 where !(rent.exists && rent.isHittable) { app.swipeDown(velocity: .slow) }
        rent.tap()
        XCTAssertTrue(rent.isSelected)
        let average = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Média por mês'")).firstMatch
        scroll(to: average)
        capture("ano-categoria")
    }

    func testStatementMonthCanBeChosen() {
        app.tabBars.buttons["Extrato"].tap()
        let month = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Mês: ")).firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 10))
        let current = month.label
        month.tap()

        XCTAssertTrue(app.staticTexts["Qual mês?"].waitForExistence(timeout: 5))
        capture("escolher-mes")
        // As compras fictícias de 32 dias atrás são sempre de outro mês.
        let earlier = Date().addingTimeInterval(-32 * 86_400)
        let name = earlier.formatted(Date.FormatStyle(locale: Locale(identifier: "pt_BR")).month(.wide))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", name)).firstMatch.tap()

        XCTAssertTrue(app.staticTexts["Qual mês?"].waitForNonExistence(timeout: 5))
        XCTAssertNotEqual(month.label, current)
        XCTAssertFalse(app.staticTexts["Hoje"].exists)
        capture("outro-mes")
    }

    func testStatementCanBeFilteredByBank() {
        app.tabBars.buttons["Extrato"].tap()
        let bank = app.buttons["Banco Horizonte"]
        XCTAssertTrue(bank.waitForExistence(timeout: 10))
        let expense = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Saídas, ")).firstMatch
        XCTAssertTrue(expense.waitForExistence(timeout: 5))
        let everyBank = expense.label

        bank.tap()
        XCTAssertTrue(bank.isSelected)
        let changed = expectation(for: NSPredicate(format: "label != %@", everyBank), evaluatedWith: expense)
        wait(for: [changed], timeout: 5)
        capture("extrato-por-banco")

        app.buttons["Todos"].tap()
        let restored = expectation(for: NSPredicate(format: "label == %@", everyBank), evaluatedWith: expense)
        wait(for: [restored], timeout: 5)
    }

    func testStatementReadsPendingPurchasesAndInstallments() {
        app.tabBars.buttons["Extrato"].tap()
        // A busca procura em todos os meses: no começo do mês, a parcela mais nova já é do anterior.
        let search = app.searchFields["Buscar"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("padaria")
        let pending = app.descendants(matching: .any)["Padaria, Restaurante, Cartão Bank, Pendente, Saída de R$\u{00a0}38,40"]
        XCTAssertTrue(pending.waitForExistence(timeout: 5))
        capture("compra-pendente")

        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "padaria".count) + "calçados")
        let installment = app.descendants(matching: .any)["Loja de calçados, Roupa, Cartão Bank, parcela 2 de 3, Saída de R$\u{00a0}133,30"]
        XCTAssertTrue(installment.waitForExistence(timeout: 5))
        capture("parcelas")
    }

    func testTransactionCategoryCanBeChangedForEveryPurchaseInThePlace() {
        openStatement()
        openTransaction("Padaria, Restaurante, Cartão Bank, Pendente, Saída de R$\u{00a0}38,40")
        XCTAssertTrue(app.buttons["Restaurante"].isSelected)
        capture("lancamento")
        scrollAboveSave(app.buttons["Presentes"])
        app.buttons["Presentes"].tap()
        XCTAssertTrue(app.buttons["Presentes"].isSelected)
        let always = app.switches["Usar sempre neste lugar"].firstMatch
        scrollAboveSave(always)
        XCTAssertEqual(always.value as? String, "0")
        always.switches.firstMatch.tap()
        app.buttons["Salvar"].tap()

        // De volta ao Extrato, a linha já mostra a mudança.
        XCTAssertTrue(app.buttons["Lançamento salvo"].waitForExistence(timeout: 5))
        capture("lancamento-salvo")
        // A lista volta rolada, e a linha pode estar atrás da barra de cima, onde o toque não chega nela.
        app.swipeDown()
        openTransaction("Padaria, Presentes, Cartão Bank, Pendente, Saída de R$\u{00a0}38,40")
        XCTAssertTrue(app.buttons["Presentes"].isSelected)
        scrollAboveSave(always)
        XCTAssertEqual(always.value as? String, "1")
    }

    func testTransactionCanLeaveTheTotals() {
        openStatement()
        openTransaction("Padaria, Restaurante, Cartão Bank, Pendente, Saída de R$\u{00a0}38,40")
        let counts = app.switches["Contar como gasto"].firstMatch
        scrollAboveSave(counts)
        counts.switches.firstMatch.tap()
        XCTAssertEqual(counts.value as? String, "0")
        capture("lancamento-fim")
        app.buttons["Salvar"].tap()
        let row = app.buttons["Padaria, Restaurante, Cartão Bank, Pendente, Fora das somas, Saída de R$\u{00a0}38,40"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        capture("fora-das-somas")
    }

    /// Um controle atrás da barra fixa conta como visível, mas o toque nele cairia no "Salvar".
    private func scrollAboveSave(_ element: XCUIElement) {
        let save = app.buttons["Salvar"]
        for _ in 0..<6 where !element.exists || element.frame.maxY > save.frame.minY { app.swipeUp(velocity: .slow) }
        XCTAssertLessThanOrEqual(element.frame.maxY, save.frame.minY)
    }

    private func openTransaction(_ label: String) {
        let row = app.buttons[label]
        _ = row.waitForExistence(timeout: 2)
        scroll(to: row)
        row.tap()
        XCTAssertTrue(app.navigationBars["Lançamento"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Salvar"].waitForExistence(timeout: 5))
    }

    func testCardCanBeBlockedAndUnblocked() {
        app.tabBars.buttons["Cartões"].tap()
        let toggle = app.switches["Bloquear cartão"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))

        toggle.switches.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["Cartão Físico, final 4825, bloqueado"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Cartão bloqueado"].waitForExistence(timeout: 5))
        capture("bloqueado")

        toggle.switches.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["Cartão Físico, final 4825"].waitForExistence(timeout: 5))
    }

    func testCategoriesCanBeCreatedEditedAndDeleted() {
        openCategories()
        XCTAssertTrue(app.buttons["Mercado, Limite por mês: R$\u{00a0}900,00"].waitForExistence(timeout: 5))
        capture("categorias")

        app.buttons["Nova categoria"].tap()
        XCTAssertTrue(app.navigationBars["Nova categoria"].waitForExistence(timeout: 5))
        app.buttons["Salvar"].tap()
        XCTAssertTrue(app.staticTexts["Dê um nome para a categoria."].waitForExistence(timeout: 5))
        let name = app.textFields["Nome"]
        name.tap()
        // A quebra de linha fecha o teclado, que cobriria o próximo campo em um iPhone pequeno.
        name.typeText("Bichos\n")
        let limit = app.textFields["Limite por mês"]
        limit.tap()
        limit.typeText("15000")
        capture("nova-categoria")
        app.buttons["Salvar"].tap()

        let created = app.buttons["Bichos, Limite por mês: R$\u{00a0}150,00"]
        XCTAssertTrue(app.navigationBars["Categorias"].waitForExistence(timeout: 5))
        scroll(to: created)
        created.tap()
        XCTAssertTrue(app.navigationBars["Editar categoria"].waitForExistence(timeout: 5))
        scroll(to: app.buttons["Animal"])
        XCTAssertTrue(app.buttons["Animal"].isSelected)
        scroll(to: app.buttons["Apagar categoria"])
        app.buttons["Apagar categoria"].tap()
        XCTAssertTrue(app.staticTexts["Nenhum lançamento usa esta categoria."].waitForExistence(timeout: 5))
        app.buttons["Apagar"].tap()
        XCTAssertTrue(app.navigationBars["Categorias"].waitForExistence(timeout: 5))
        XCTAssertTrue(created.waitForNonExistence(timeout: 5))
    }

    func testDeletingACategoryMovesItsTransactions() {
        openCategories()
        app.buttons[restaurants].tap()
        XCTAssertTrue(app.navigationBars["Editar categoria"].waitForExistence(timeout: 5))
        capture("editar-categoria")
        scroll(to: app.buttons["Apagar categoria"])
        app.buttons["Apagar categoria"].tap()
        let destination = app.buttons["Mercado"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5))
        capture("apagar-categoria")
        destination.tap()

        XCTAssertTrue(app.navigationBars["Categorias"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[restaurants].waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Extrato"].tap()
        let spending = app.buttons["Gastos do mês"]
        XCTAssertTrue(spending.waitForExistence(timeout: 10))
        spending.tap()
        // No gráfico, o nome é o rótulo da barra, e a soma é o valor dela.
        XCTAssertTrue(app.descendants(matching: .any)["Mercado"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Restaurante'")).firstMatch.exists)
    }

    private func monthName(monthsAgo count: Int) -> String {
        let date = Calendar.current.date(byAdding: .month, value: -count, to: Date()) ?? Date()
        return date.formatted(Date.FormatStyle(locale: Locale(identifier: "pt_BR")).month(.wide))
    }

    /// A lista só cria as linhas que estão perto da tela.
    private func scroll(to element: XCUIElement) {
        // Devagar: em uma tela baixa, um gesto rápido passa direto pela linha.
        for _ in 0..<12 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists, "Não apareceu ao rolar: \(element)")
    }

    func testAppearanceAndColorCanBeChangedInSettings() {
        let settings = app.buttons["Ajustes"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Ajustes"].waitForExistence(timeout: 5))
        XCTAssertTrue(selectedOption("Automático").waitForExistence(timeout: 5))
        XCTAssertTrue(selectedOption("Verde").exists)

        option("Escuro").tap()
        option("Azul").tap()
        XCTAssertTrue(selectedOption("Escuro").waitForExistence(timeout: 5))
        XCTAssertTrue(selectedOption("Azul").waitForExistence(timeout: 5))
        capture("ajustes-escuro-azul")

        app.navigationBars["Ajustes"].buttons.firstMatch.tap()
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        capture("inicio-escuro-azul")
    }

    /// O tipo da linha de um `Picker` varia com o conteúdo dela: a busca é só pelo nome.
    private func option(_ label: String) -> XCUIElement {
        app.descendants(matching: .any)[label].firstMatch
    }

    private func selectedOption(_ label: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND selected == true", label))
            .firstMatch
    }
}
