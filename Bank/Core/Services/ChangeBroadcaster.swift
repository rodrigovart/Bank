import Foundation

/// Distribui um mesmo aviso de mudança para vários ouvintes.
final class ChangeBroadcaster: @unchecked Sendable {
    private let lock = NSLock()
    private var listeners: [UUID: AsyncStream<Void>.Continuation] = [:]

    func stream() -> AsyncStream<Void> {
        // Avisos acumulados valem por um: quem ouve recarrega tudo de uma vez.
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            lock.withLock { listeners[id] = continuation }
            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.lock.withLock { self.listeners[id] = nil }
            }
        }
    }

    func send() {
        let current = lock.withLock { Array(listeners.values) }
        current.forEach { $0.yield() }
    }
}
