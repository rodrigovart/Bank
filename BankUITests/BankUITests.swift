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
        let shortcut = app.buttons["Ver extrato"]
        XCTAssertTrue(shortcut.waitForExistence(timeout: 10))
        shortcut.tap()
        XCTAssertTrue(app.navigationBars["Extrato"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Extrato"].isSelected)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
