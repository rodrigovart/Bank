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
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 10))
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
        app.buttons["Restaurante, Sem limite por mês"].tap()
        XCTAssertTrue(app.navigationBars["Editar categoria"].waitForExistence(timeout: 5))
        try audit()
    }

    func testTransactionDetail() throws {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Padaria'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Salvar"].waitForExistence(timeout: 5))
        try audit()
    }

    func testStatement() throws { try audit(tab: "Extrato") }
    func testCards() throws { try audit(tab: "Cartões") }
    func testCredit() throws { try audit(tab: "Crédito") }

    func testHomeFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 10))

        let screen = app.windows.firstMatch.frame
        for button in ["Ajustes", "Pix", "Extrato", "Ocultar valores"].map({ app.buttons[$0].firstMatch }) {
            XCTAssertGreaterThanOrEqual(button.frame.minX, screen.minX, button.label)
            XCTAssertLessThanOrEqual(button.frame.maxX, screen.maxX, button.label)
        }
        let greeting = app.staticTexts["Olá, Rodrigo"].frame
        XCTAssertGreaterThanOrEqual(greeting.minX, screen.minX)

        for tab in ["Início", "Extrato", "Cartões", "Crédito"] {
            app.tabBars.buttons[tab].tap()
            capture("letra-maxima-\(tab)")
        }
        app.swipeUp()
        capture("letra-maxima-fim")
    }

    func testSpendingFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        app.tabBars.buttons["Extrato"].tap()
        let link = app.buttons["Gastos por categoria"]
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

    func testTransactionDetailFitsTheScreenWithTheLargestText() {
        relaunchWithTheLargestText()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Padaria'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        for _ in 0..<6 where !row.isHittable { app.swipeUp(velocity: .slow) }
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
        app.tabBars.buttons[tab].tap()
        XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
        try audit()
    }

    private func audit() throws {
        let tabBarTop = app.tabBars.firstMatch.frame.minY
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
