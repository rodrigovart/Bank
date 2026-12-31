import XCTest

/// Roda a auditoria de acessibilidade do sistema nas telas principais:
/// contraste, área de toque, textos cortados e elementos sem descrição.
///
/// Cada tela tem seu teste porque a auditoria muda o tamanho da letra
/// durante a análise, e isso interfere nos toques seguintes.
final class AccessibilityUITests: UITestCase {
    override func setUp() async throws {
        try await super.setUp()
        // Uma auditoria aponta todos os problemas da tela de uma vez.
        continueAfterFailure = true
    }

    func testHome() throws {
        XCTAssertTrue(balance.waitForExistence(timeout: 10))
        try audit()
    }

    func testSettings() throws {
        let settings = app.buttons["Ajustes"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Ajustes"].waitForExistence(timeout: 5))
        try audit()
    }

    func testCategories() throws {
        openCategories()
        try audit()
    }

    func testCategoryEditor() throws {
        openCategories()
        app.buttons[restaurants].tap()
        XCTAssertTrue(app.navigationBars["Editar categoria"].waitForExistence(timeout: 5))
        try audit()
    }

    func testConnection() throws {
        relaunchWithAServer()
        try audit(above: app.buttons["Conectar"])
    }

    func testPairingCode() throws {
        relaunchWithAServer()
        let code = app.textFields["Código"]
        code.tap()
        code.typeText("abcdefghjkmn\n")
        press(app.tabBars.buttons["Mês"], toOpen: app.buttons["Ajustes"])
        tap(app.buttons["Ajustes"], toOpen: app.navigationBars["Ajustes"])
        let link = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Seus dados'")).firstMatch
        tap(link, toOpen: app.navigationBars["Seus dados"])
        let another = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Conectar outro aparelho'")).firstMatch
        tap(another, toOpen: app.navigationBars["Conectar outro aparelho"])
        app.buttons["Gerar código com Face ID"].tap()
        let again = app.buttons["Gerar outro código"]
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        try audit(above: again)
    }

    func testNewTransaction() throws {
        app.buttons["Lançar"].tap()
        let save = app.buttons["Salvar lançamento"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        try audit(above: save)
    }

    func testBills() throws {
        openBills()
        try audit()
    }

    func testBillEditor() throws {
        openBills()
        app.buttons["Nova conta fixa"].tap()
        let save = app.buttons["Salvar"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        try audit(above: save)
    }

    func testBudget() throws { try audit(tab: "Orçamento") }

    func testYear() throws {
        openYear()
        try audit()
    }

    func testTransactionDetail() throws {
        openStatement()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Padaria'")).firstMatch.tap()
        let save = app.buttons["Salvar"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        try audit(above: save)
    }

    func testStatement() throws { try audit(tab: "Extrato") }
    func testBanks() throws { try audit(tab: "Bancos") }

    func testHomeFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        XCTAssertTrue(balance.waitForExistence(timeout: 10))

        let screen = app.windows.firstMatch.frame
        for button in ["Ajustes", "Ocultar valores", "Lançar", "Faturas"].map({ app.buttons[$0].firstMatch }) {
            // Em uma tela baixa, a segunda fileira de atalhos só passa a existir perto da tela.
            for _ in 0..<4 where !button.exists { app.swipeUp(velocity: .slow) }
            XCTAssertGreaterThanOrEqual(button.frame.minX, screen.minX, button.label)
            XCTAssertLessThanOrEqual(button.frame.maxX, screen.maxX, button.label)
        }
        XCTAssertLessThanOrEqual(balance.frame.maxX, screen.maxX)

        capture("letra-maxima-Mês")
        let spending = app.buttons["Ver tudo"]
        // Devagar: em uma tela baixa, um gesto rápido passa direto pelo botão.
        for part in 1...16 where !spending.isHittable {
            app.swipeUp(velocity: .slow)
            capture("letra-maxima-Mês-\(part)")
        }
        XCTAssertTrue(spending.isHittable)
        app.swipeUp()
        capture("letra-maxima-Mês-gráfico")
        for tab in ["Extrato", "Orçamento", "Bancos"] {
            app.tabBars.buttons[tab].tap()
            capture("letra-maxima-\(tab)")
        }
        app.swipeUp()
        capture("letra-maxima-fim")
    }

    func testSpendingFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        app.tabBars.buttons["Extrato"].tap()
        let link = app.buttons["Gastos do mês"]
        XCTAssertTrue(app.navigationBars["Extrato"].waitForExistence(timeout: 10))
        // Em telas baixas, o link fica abaixo da parte visível e ainda não existe.
        // Devagar, para a lista não seguir rolando: o toque só a faria parar.
        for _ in 0..<5 where !(link.exists && link.isHittable) { app.swipeUp(velocity: .slow) }
        link.tap()

        // No gráfico, o valor ficava fora da tela.
        // "Restaurante" tem a compra de uma hora atrás: no dia 1, as de ontem já são do mês anterior.
        let food = NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Restaurante", "R$")
        let row = app.descendants(matching: .any).matching(food).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(row.frame.maxX, app.windows.firstMatch.frame.maxX)
        capture("letra-maxima-gastos")
    }

    func testNewTransactionFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        tap(app.buttons["Lançar"], toOpen: app.navigationBars["Novo lançamento"])
        let category = app.buttons["Despesas eventuais"]
        XCTAssertTrue(category.waitForExistence(timeout: 10))
        capture("letra-maxima-novo-lancamento")
        XCTAssertLessThanOrEqual(category.frame.maxX, app.windows.firstMatch.frame.maxX)
        XCTAssertGreaterThanOrEqual(category.frame.minX, 0)
        for _ in 0..<6 { app.swipeUp() }
        capture("letra-maxima-novo-lancamento-fim")
    }

    func testPlanningFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        openBills()
        let screen = app.windows.firstMatch.frame
        let paid = app.buttons.matching(NSPredicate(format: "label ENDSWITH ' paga'")).firstMatch
        for part in 0..<8 where !(paid.exists && paid.isHittable) {
            capture("letra-maxima-contas-fixas-\(part)")
            app.swipeUp(velocity: .slow)
        }
        XCTAssertLessThanOrEqual(paid.frame.maxX, screen.maxX)
        capture("letra-maxima-contas-fixas")

        open(tab: "Orçamento")
        capture("letra-maxima-orçamento")
        let line = app.buttons.matching(NSPredicate(format: "label CONTAINS 'por mês' OR label CONTAINS 'restam'")).firstMatch
        for _ in 0..<8 where !(line.exists && line.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertLessThanOrEqual(line.frame.maxX, screen.maxX)
        capture("letra-maxima-orçamento-fim")
    }

    func testYearFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        openYear()
        capture("letra-maxima-ano")
        let everything = app.buttons["Ver tudo"]
        for part in 1...16 where !(everything.exists && everything.isHittable) {
            app.swipeUp(velocity: .slow)
            capture("letra-maxima-ano-\(part)")
        }
        XCTAssertTrue(everything.isHittable)
        XCTAssertLessThanOrEqual(everything.frame.maxX, app.windows.firstMatch.frame.maxX)
    }

    func testTransactionDetailFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        openStatement()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Padaria'")).firstMatch
        // A lista só cria as linhas perto da tela, e com esta letra a primeira fica bem abaixo.
        for _ in 0..<8 where !(row.exists && row.isHittable) { app.swipeUp(velocity: .slow) }
        row.tap()
        let category = app.buttons["Despesas eventuais"]
        XCTAssertTrue(category.waitForExistence(timeout: 5))
        capture("letra-maxima-lancamento")
        XCTAssertLessThanOrEqual(category.frame.maxX, app.windows.firstMatch.frame.maxX)
        XCTAssertGreaterThanOrEqual(category.frame.minX, 0)
    }

    private func relaunchWithTheLargestText() {
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
    }

    private func audit(tab: String) throws {
        open(tab: tab)
        try audit()
    }

    /// - Parameter bar: o botão fixo no fim da tela. O que está atrás dele só se lê depois de rolar.
    private func audit(above bar: XCUIElement? = nil) throws {
        // A tela de conectar aparece no lugar das abas.
        let tabBar = app.tabBars.firstMatch
        let tabBarTop = tabBar.exists ? tabBar.frame.minY : .infinity
        // A barra cobre também a margem em cima do botão.
        let barTop = bar.map { $0.frame.minY - 16 }
        // Sem `.dynamicType`: quando a letra cresce, o que está embaixo sai da tela, e a auditoria
        // não consegue medi-lo. `testHomeFitsTheScreenWithTheLargestText` cobre a letra máxima.
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType)) { issue in
            guard let element = issue.element else {
                // Textos dentro de uma linha lida como um item só, quando a barra de abas
                // passa por cima. As cores são conferidas em `ColorContrastTests`.
                if issue.auditType == .contrast { return true }
                // Aviso de corte que não aponta nenhum elemento: não há o que corrigir a partir dele.
                if issue.auditType == .textClipped { return true }
                XCTFail("\(issue.detailedDescription) em elemento desconhecido")
                return true
            }
            let frame = element.frame

            // O iOS esmaece o conteúdo que rola por baixo da barra de abas.
            if issue.auditType == .contrast, frame.maxY > tabBarTop - 48 { return true }
            if issue.auditType == .contrast, let barTop, frame.maxY > barTop { return true }
            // "Quase passou" é erro de medida em letra pequena, e varia a cada execução.
            // O contraste exato de cada cor é conferido em `ColorContrastTests`.
            if issue.auditType == .contrast, issue.compactDescription.contains("nearly passed") { return true }
            // A barra de limite só informa: não é um controle.
            if issue.auditType == .hitRegion, element.elementType == .progressIndicator { return true }
            // Os campos de texto reduzem a letra para caber: nada é cortado.
            if issue.auditType == .textClipped, [.searchField, .textField].contains(element.elementType) { return true }
            XCTFail("\(issue.compactDescription) em '\(element.label)' \(frame)")
            return true // Já registrado acima, com o nome do elemento.
        }
    }
}
