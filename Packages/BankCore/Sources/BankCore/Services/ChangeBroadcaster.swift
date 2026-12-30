import Foundation
import os

/// Distribui um mesmo aviso de mudança para vários ouvintes.
public final class ChangeBroadcaster: Sendable {
    /// A trava guarda os ouvintes: não há como lê-los sem passar por ela.
    private let listeners = OSAllocatedUnfairLock(initialState: [UUID: AsyncStream<Void>.Continuation]())

    public init() {}

    public func stream() -> AsyncStream<Void> {
        // Avisos acumulados valem por um: quem ouve recarrega tudo de uma vez.
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            listeners.withLock { $0[id] = continuation }
            continuation.onTermination = { [weak self] _ in
                self?.listeners.withLock { $0[id] = nil }
            }
        }
    }

    public func send() {
        let current = listeners.withLock { Array($0.values) }
        current.forEach { $0.yield() }
    }
}
