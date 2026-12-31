import Foundation
import os

/// Um relógio que o teste adianta, para conferir a virada do dia ou do mês.
public final class Clock: Sendable {
    private let time: OSAllocatedUnfairLock<Date>

    public var now: Date {
        get { time.withLock { $0 } }
        set { time.withLock { $0 = newValue } }
    }

    public init(now: Date) { time = OSAllocatedUnfairLock(initialState: now) }
}
