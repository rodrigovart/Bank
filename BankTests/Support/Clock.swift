import Foundation

/// Um relógio que o teste adianta, para conferir a virada do dia ou do mês.
@MainActor
final class Clock {
    var now: Date
    init(now: Date) { self.now = now }
}
