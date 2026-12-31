import Foundation

/// Um mês do calendário, do dia 1 ao último dia.
public struct CalendarMonth: Hashable, Comparable, Identifiable, Sendable {
    public let start: Date
    /// Primeiro instante do mês seguinte, que já não faz parte deste.
    public let end: Date
    private let calendar: Calendar

    public var id: Date { start }

    public init(containing date: Date, calendar: Calendar = .current) {
        let interval = calendar.dateInterval(of: .month, for: date)
        start = interval?.start ?? date
        end = interval?.end ?? date
        self.calendar = calendar
    }

    /// O mês anterior.
    public var previous: CalendarMonth {
        CalendarMonth(containing: calendar.date(byAdding: .month, value: -1, to: start) ?? start, calendar: calendar)
    }

    public var lastDay: Date { date(ofDay: 31) }

    /// O começo do dia pedido ou, se o mês não chega até ele, do último.
    public func date(ofDay day: Int) -> Date {
        let last = calendar.range(of: .day, in: .month, for: start)?.count ?? 28
        return calendar.date(byAdding: .day, value: min(max(day, 1), last) - 1, to: start) ?? start
    }

    /// Quantos dias faltam para o mês acabar, contando o de `date`.
    public func daysLeft(from date: Date) -> Int {
        guard contains(date) else { return 0 }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: end).day ?? 0
    }

    public func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    /// Para o meio de uma frase: "dezembro" ou, em outro ano, "dezembro de 2025".
    public func name(now: Date = Date()) -> String {
        let style = Date.FormatStyle(locale: Locale(identifier: "pt_BR"), calendar: calendar, timeZone: calendar.timeZone)
            .month(.wide)
        let isSameYear = calendar.isDate(start, equalTo: now, toGranularity: .year)
        return start.formatted(isSameYear ? style : style.year())
    }

    /// Para um título ou uma opção: só a primeira letra muda, e o "de" continua minúsculo.
    public func title(now: Date = Date()) -> String {
        let name = name(now: now)
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    public static func < (first: CalendarMonth, second: CalendarMonth) -> Bool {
        first.start < second.start
    }
}
