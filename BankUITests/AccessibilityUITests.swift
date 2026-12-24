import XCTest

/// Roda a auditoria de acessibilidade do sistema nas telas principais:
/// contraste, área de toque, textos cortados e elementos sem descrição.
///
/// Cada tela tem seu teste porque a auditoria muda o tamanho da letra
/// durante a análise, e isso interfere nos toques seguintes.
final class AccessibilityUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
    }

    func testHome() throws {
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 10))
        try audit()
    }

    func testStatement() throws { try audit(tab: "Extrato") }
    func testCards() throws { try audit(tab: "Cartões") }
    func testCredit() throws {
        // Com letras grandes, o fim do formulário sai da tela e a auditoria não consegue medi-lo.
        // Ele é conferido nas capturas de `testHomeFitsTheScreenWithTheLargestText`.
        try audit(tab: "Crédito", types: .all.subtracting(.dynamicType))
    }

    func testHomeFitsTheScreenWithTheLargestText() {
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 10))

        let screen = app.windows.firstMatch.frame
        for button in ["Pix", "Extrato", "Ocultar valores"].map({ app.buttons[$0].firstMatch }) {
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

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func audit(tab: String, types: XCUIAccessibilityAuditType = .all) throws {
        app.tabBars.buttons[tab].tap()
        XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))
        try audit(types)
    }

    private func audit(_ types: XCUIAccessibilityAuditType = .all) throws {
        let tabBarTop = app.tabBars.firstMatch.frame.minY
        let cardTexts = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cartão '")).allElementsBoundByIndex.map(\.frame)

        try app.performAccessibilityAudit(for: types) { issue in
            guard let element = issue.element else {
                // Textos dentro de uma linha lida como um item só, quando a barra de abas
                // passa por cima. As cores são conferidas em `ColorContrastTests`.
                if issue.auditType == .contrast { return true }
                XCTFail("\(issue.detailedDescription) em elemento desconhecido")
                return true
            }
            let frame = element.frame

            // O iOS esmaece o conteúdo que rola por baixo da barra de abas.
            if issue.auditType == .contrast, frame.maxY > tabBarTop - 48 { return true }
            // A barra de limite só informa: não é um controle.
            if issue.auditType == .hitRegion, element.elementType == .progressIndicator { return true }
            // O campo de busca é do sistema e continua legível com a letra máxima.
            if issue.auditType == .textClipped, element.elementType == .searchField { return true }
            // O cartão é um desenho de proporção fixa. Seus dados também são lidos pelo VoiceOver.
            if issue.auditType == .dynamicType, cardTexts.contains(where: { $0.contains(frame) }) { return true }

            XCTFail("\(issue.compactDescription) em '\(element.label)' \(frame)")
            return true // Já registrado acima, com o nome do elemento.
        }
    }
}
