import Foundation

/// Um mês do calendário, do dia 1 ao último dia.
struct CalendarMonth: Hashable, Comparable, Identifiable {
    let start: Date
    /// Primeiro instante do mês seguinte, que já não faz parte deste.
    let end: Date
    private let calendar: Calendar

    var id: Date { start }

    init(containing date: Date, calendar: Calendar = .current) {
        let interval = calendar.dateInterval(of: .month, for: date)
        start = interval?.start ?? date
        end = interval?.end ?? date
        self.calendar = calendar
    }

    func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    /// Para o meio de uma frase: "dezembro" ou, em outro ano, "dezembro de 2025".
    func name(now: Date = Date()) -> String {
        let style = Date.FormatStyle(locale: Locale(identifier: "pt_BR"), calendar: calendar, timeZone: calendar.timeZone)
            .month(.wide)
        let isSameYear = calendar.isDate(start, equalTo: now, toGranularity: .year)
        return start.formatted(isSameYear ? style : style.year())
    }

    /// Para um título ou uma opção: só a primeira letra muda, e o "de" continua minúsculo.
    func title(now: Date = Date()) -> String {
        let name = name(now: now)
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    static func < (first: CalendarMonth, second: CalendarMonth) -> Bool {
        first.start < second.start
    }
}
