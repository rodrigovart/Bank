import XCTest

/// Base dos ataques: controla o app instalado, o sensor biométrico do simulador e o sistema.
class ProbeCase: XCTestCase {
    enum Biometry { case accepted, rejected }

    let app = XCUIApplication(bundleIdentifier: "com.rodrigovart.Bank")
    let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Guarda a tela inteira, inclusive o que o sistema mostra por cima do app.
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Responde ao pedido de digital como o dono do aparelho ou como outra pessoa.
    func answerBiometry(_ answer: Biometry) {
        let name = "com.apple.BiometricKit_Sim.fingerTouch." + (answer == .accepted ? "match" : "nomatch")
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true)
    }

    /// Sai do app sem fechá-lo. O iOS guarda a miniatura do seletor de apps, que vai para as evidências.
    func sendToBackground() {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5) || app.wait(for: .runningBackgroundSuspended, timeout: 5))
    }
}
