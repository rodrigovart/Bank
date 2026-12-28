import XCTest

/// Base dos testes de interface: abre o app com dados em memória e guarda capturas de tela.
/// O QA publica as capturas no PR.
class UITestCase: XCTestCase {
    private(set) var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        // Um toque dado enquanto o app ainda abre se perde, e o teste seguiria na tela errada.
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 15), "O app não abriu na tela inicial")
    }

    override func tearDown() {
        // Aqui `hasSucceeded` ainda é falso até em teste que passou: só a contagem vale.
        if let testRun, testRun.totalFailureCount > 0 {
            capture("falha")
        }
        super.tearDown()
    }

    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
