import XCTest

/// Base dos testes de interface: abre o app com dados em memória e guarda capturas de tela.
/// O QA publica as capturas no PR.
class UITestCase: XCTestCase {
    private(set) var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
    }

    override func tearDown() {
        if let testRun, !testRun.hasSucceeded {
            capture("falha-\(invocation?.selector.description ?? "teste")")
        }
    }

    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
