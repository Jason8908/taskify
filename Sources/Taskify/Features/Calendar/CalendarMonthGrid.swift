import Foundation

struct CalendarDayCell: Identifiable, Equatable, Hashable, Sendable {
    let date: Date
    let dayNumber: Int
    let isInDisplayedMonth: Bool
    let isToday: Bool

    var id: Date { date }
}

struct CalendarMonthGrid: Equatable, Hashable, Sendable {
    let monthStart: Date
    let weeks: [[CalendarDayCell]]
    let weekdaySymbols: [String]

    var days: [CalendarDayCell] { weeks.flatMap { $0 } }

    static func monthStart(for date: Date, calendar: Calendar) -> Date {
        let components = calendar.dateComponents([.year, .month], from: date)
        return calendar.startOfDay(for: calendar.date(from: components)!)
    }

    static func steppingMonth(by offset: Int, from month: Date, calendar: Calendar) -> Date {
        let start = monthStart(for: month, calendar: calendar)
        let stepped = calendar.date(byAdding: .month, value: offset, to: start) ?? start
        return monthStart(for: stepped, calendar: calendar)
    }

    static func weekdaySymbols(calendar: Calendar, locale: Locale? = nil) -> [String] {
        var symbolsCalendar = calendar
        if let locale {
            symbolsCalendar.locale = locale
        }
        let symbols = symbolsCalendar.shortWeekdaySymbols
        let firstIndex = (calendar.firstWeekday - 1 + symbols.count) % symbols.count
        return Array(symbols[firstIndex...]) + Array(symbols[..<firstIndex])
    }

    static func generate(
        for month: Date,
        referenceDate: Date,
        calendar: Calendar,
        locale: Locale? = nil
    ) -> CalendarMonthGrid {
        let monthStart = monthStart(for: month, calendar: calendar)
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let leadingCount = (firstWeekday - calendar.firstWeekday + 7) % 7
        let daysInMonth = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let requiredWeeks = Int(ceil(Double(leadingCount + daysInMonth) / 7.0))
        let weekCount = max(5, requiredWeeks)
        let firstDate = calendar.date(byAdding: .day, value: -leadingCount, to: monthStart) ?? monthStart
        let today = calendar.startOfDay(for: referenceDate)
        let monthComponents = calendar.dateComponents([.year, .month], from: monthStart)

        let cells = (0..<(weekCount * 7)).map { offset in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: firstDate) ?? firstDate)
            let components = calendar.dateComponents([.year, .month], from: date)
            return CalendarDayCell(
                date: date,
                dayNumber: calendar.component(.day, from: date),
                isInDisplayedMonth: components.year == monthComponents.year && components.month == monthComponents.month,
                isToday: calendar.isDate(date, inSameDayAs: today))
        }
        let weeks = stride(from: 0, to: cells.count, by: 7).map { start in
            Array(cells[start..<(start + 7)])
        }

        return CalendarMonthGrid(
            monthStart: monthStart,
            weeks: weeks,
            weekdaySymbols: weekdaySymbols(calendar: calendar, locale: locale))
    }
}
