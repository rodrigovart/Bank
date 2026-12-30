import Foundation

extension Date {
    /// "Hoje", "Ontem", "27 de dezembro" ou, em outro ano, "27 de dezembro de 2025".
    public func dayTitle(now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(self, inSameDayAs: now) { return "Hoje" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(self, inSameDayAs: yesterday) { return "Ontem" }

        let isSameYear = calendar.isDate(self, equalTo: now, toGranularity: .year)
        let style = Date.FormatStyle(locale: Locale(identifier: "pt_BR"), calendar: calendar, timeZone: calendar.timeZone)
            .day().month(.wide)
        return formatted(isSameYear ? style : style.year())
    }

    /// Para o meio de uma frase: "31 de dezembro".
    public var dayAndMonth: String { formatted(Date.FormatStyle(locale: Locale(identifier: "pt_BR")).day().month(.wide)) }

    public var dayNumber: Int { Calendar.current.component(.day, from: self) }
}
