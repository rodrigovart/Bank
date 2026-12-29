import XCTest

/// Base dos testes de interface: abre o app com dados em memória e guarda capturas de tela.
/// O QA publica as capturas no PR.
@MainActor
class UITestCase: XCTestCase {
    private(set) var app: XCUIApplication!

    // Sem `super`: a versão do `XCTestCase` é vazia, e o Xcode do CI recusa a chamada a partir do `MainActor`.
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        // Um toque dado enquanto o app ainda abre se perde, e o teste seguiria na tela errada.
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 15), "O app não abriu na tela inicial")
    }

    override func tearDown() async throws {
        // Aqui `hasSucceeded` ainda é falso até em teste que passou: só a contagem vale.
        if let testRun, testRun.totalFailureCount > 0 {
            capture("falha")
        }
    }

    func openCategories() {
        app.buttons["Ajustes"].tap()
        let link = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Categorias'")).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        link.tap()
        XCTAssertTrue(app.buttons["Restaurante, Sem limite por mês"].waitForExistence(timeout: 5))
    }

    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
