import XCTest
@testable import Bank

@MainActor
final class PrivacyShieldTests: XCTestCase {
    func testCoversTheWholeScreenOnlyInTheBackground() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        // Central própria: o app que hospeda os testes tem o seu `PrivacyShield` ouvindo a padrão.
        let center = NotificationCenter()
        let shield = PrivacyShield(center: center)
        XCTAssertNil(shield.cover)

        center.post(name: UIScene.didEnterBackgroundNotification, object: scene)
        let cover = try XCTUnwrap(shield.cover)
        XCTAssertFalse(cover.isHidden)
        XCTAssertGreaterThan(cover.windowLevel, .alert, "Precisa ficar por cima das sheets e dos alertas")
        XCTAssertEqual(cover.bounds.size, scene.screen.bounds.size)

        center.post(name: UIScene.willEnterForegroundNotification, object: scene)
        XCTAssertNil(shield.cover)
        XCTAssertTrue(cover.isHidden)
    }
}
