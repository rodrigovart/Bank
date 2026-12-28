import XCTest

/// Mede e mostra no relatório do QA. Não há limite: no simulador, o tempo varia com a máquina.
final class PerformanceUITests: UITestCase {
    func testLaunchTime() {
        // `UITestCase` já abriu o app: a medida começa com ele fechado.
        app.terminate()
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }
}
