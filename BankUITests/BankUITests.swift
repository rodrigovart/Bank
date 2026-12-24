import XCTest

/// Percorre o app como um usuário, com dados em memória e sem atraso artificial.
final class BankUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
    }

    func testEveryTabOpensItsScreen() {
        XCTAssertTrue(app.staticTexts["Saldo em conta"].waitForExistence(timeout: 10))
        capture("inicio")

        for (tab, title) in [("Extrato", "Extrato"), ("Cartões", "Cartões"), ("Crédito", "Crédito")] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "A aba \(tab) não abriu")
            capture(tab)
        }
    }

    func testStatementShortcutSwitchesTab() {
        let shortcut = app.buttons["Ver todas"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 10))
        shortcut.tap()
        XCTAssertTrue(app.navigationBars["Extrato"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Extrato"].isSelected)
    }

    func testBalanceCanBeHiddenAndShown() {
        let balance = app.staticTexts["R$\u{00a0}12.480,90"]
        XCTAssertTrue(balance.waitForExistence(timeout: 10))

        app.buttons["Ocultar valores"].tap()
        XCTAssertTrue(app.staticTexts["Valor oculto"].waitForExistence(timeout: 5))
        XCTAssertFalse(balance.exists)
        capture("oculto")

        app.buttons["Mostrar valores"].tap()
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
