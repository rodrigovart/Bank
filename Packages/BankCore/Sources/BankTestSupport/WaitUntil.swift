import XCTest

public struct WaitTimeout: Error {}

/// Espera uma condição assíncrona sem depender de um tempo fixo.
@MainActor
public func waitUntil(
    timeout: Duration = .seconds(5),
    file: StaticString = #filePath,
    line: UInt = #line,
    _ condition: @MainActor () -> Bool
) async throws {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while !condition() {
        guard clock.now < deadline else {
            XCTFail("A condição não foi atendida a tempo", file: file, line: line)
            throw WaitTimeout()
        }
        try await Task.sleep(for: .milliseconds(10))
    }
}
