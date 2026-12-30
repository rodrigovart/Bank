import XCTest

/// Base dos testes de interface: abre o app com dados em memória e guarda capturas de tela.
/// O QA publica as capturas no PR.
@MainActor
class UITestCase: XCTestCase {
    private(set) var app: XCUIApplication!

    /// O valor é lido com o nome dele, e só o nome não muda durante um teste.
    var balance: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Saldo do mês, ")).firstMatch
    }

    /// A linha de uma categoria com limite, nos Ajustes.
    let restaurants = "Restaurante, Limite por mês: R$\u{00a0}300,00"

    // Sem `super`: a versão do `XCTestCase` é vazia, e o Xcode do CI recusa a chamada a partir do `MainActor`.
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        // Um toque dado enquanto o app ainda abre se perde, e o teste seguiria na tela errada.
        XCTAssertTrue(balance.waitForExistence(timeout: 15), "O app não abriu na tela inicial")
    }

    override func tearDown() async throws {
        // Aqui `hasSucceeded` ainda é falso até em teste que passou: só a contagem vale.
        if let testRun, testRun.totalFailureCount > 0 {
            capture("falha")
        }
    }

    func openStatement() {
        open(tab: "Extrato")
    }

    func open(tab: String) {
        press(app.tabBars.buttons[tab], toOpen: app.navigationBars[tab])
    }

    /// Rola até o botão, se preciso, e toca nele.
    func tap(_ button: XCUIElement, toOpen screen: XCUIElement) {
        _ = button.waitForExistence(timeout: 10)
        // Com a maior letra, em uma tela baixa, o botão começa abaixo da parte visível, e a grade de atalhos nem o criou ainda.
        for _ in 0..<6 where !isAboveTheTabBar(button) { app.swipeUp(velocity: .slow) }
        press(button, toOpen: screen)
    }

    /// O sistema diz que dá para tocar no que está atrás da barra de abas, mas o toque cai na barra.
    private func isAboveTheTabBar(_ button: XCUIElement) -> Bool {
        guard button.exists, button.isHittable else { return false }
        let bar = app.tabBars.firstMatch
        return !bar.exists || button.frame.maxY <= bar.frame.minY
    }

    /// Só para chegar à tela que o teste confere. Logo que o app abre, o simulador às vezes perde o primeiro toque.
    /// Que um toque basta, quem confere são `testEveryTabOpensItsScreen` e `testAppearanceAndColorCanBeChangedInSettings`.
    private func press(_ button: XCUIElement, toOpen screen: XCUIElement) {
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Não apareceu: \(button)")
        for _ in 0..<2 where !screen.exists {
            button.tap()
            _ = screen.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(screen.exists, "Não abriu: \(screen)")
    }

    func openCategories() {
        tap(app.buttons["Ajustes"], toOpen: app.navigationBars["Ajustes"])
        let link = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Categorias'")).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
        XCTAssertTrue(app.buttons[restaurants].waitForExistence(timeout: 5))
    }

    /// Abre o app ligado a um servidor de mentira. Ele aceita um código e um pedido de conferir, e o resto está fora do ar.
    func relaunchWithAServer() {
        app.terminate()
        app.launchArguments.append("-ui-testing-server")
        app.launch()
        XCTAssertTrue(app.textFields["Código"].waitForExistence(timeout: 15), "Sem a chave, o app abre na tela de conectar")
    }

    func openBills() {
        tap(app.buttons["Contas fixas"], toOpen: app.navigationBars["Contas fixas"])
        XCTAssertTrue(app.staticTexts["A pagar"].waitForExistence(timeout: 5))
    }

    func openYear() {
        tap(app.buttons["Ano"], toOpen: app.navigationBars["Últimos 12 meses"])
        let month = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Mês: ")).firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 10))
    }

    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
