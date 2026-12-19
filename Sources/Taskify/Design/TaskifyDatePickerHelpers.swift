import Foundation

enum TaskifyTimePeriod: String, CaseIterable, Equatable, Hashable, Sendable {
    case am
    case pm

    var title: String {
        switch self {
        case .am: "AM"
        case .pm: "PM"
        }
    }

    var toggled: TaskifyTimePeriod {
        switch self {
        case .am: .pm
        case .pm: .am
        }
    }
}

enum TaskifyTimePreset: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable {
    case morning
    case noon
    case afternoon
    case evening

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: "9:00 AM"
        case .noon: "12:00 PM"
        case .afternoon: "3:00 PM"
        case .evening: "6:00 PM"
        }
    }

    var shortTitle: String {
        switch self {
        case .morning: "9 AM"
        case .noon: "12 PM"
        case .afternoon: "3 PM"
        case .evening: "6 PM"
        }
    }

    var hour24: Int {
        switch self {
        case .morning: 9
        case .noon: 12
        case .afternoon: 15
        case .evening: 18
        }
    }

    var minute: Int { 0 }
}

struct TaskifyClockComponents: Equatable, Hashable, Sendable {
    let hour12: Int
    let minute: Int
    let period: TaskifyTimePeriod

    var hour24: Int {
        switch (hour12, period) {
        case (12, .am): 0
        case (12, .pm): 12
        case (_, .am): hour12
        case (_, .pm): hour12 + 12
        }
    }

    var formattedHour: String { String(hour12) }
    var formattedMinute: String { String(format: "%02d", minute) }
}

enum TaskifyDatePickerHelpers {
    static func selectingCalendarDay(
        _ targetDay: Date,
        preservingTimeFrom current: Date,
        calendar: Calendar = .current
    ) -> Date {
        let target = calendar.dateComponents([.year, .month, .day], from: targetDay)
        let time = calendar.dateComponents([.hour, .minute, .second], from: current)
        let dayStart = calendar.date(from: target) ?? calendar.startOfDay(for: targetDay)

        return settingTime(
            hour24: time.hour ?? 0,
            minute: time.minute ?? 0,
            second: time.second ?? 0,
            on: dayStart,
            calendar: calendar)
    }

    static func clockComponents(from date: Date, calendar: Calendar = .current) -> TaskifyClockComponents {
        let hour24 = calendar.component(.hour, from: date)
        let hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return TaskifyClockComponents(
            hour12: hour12,
            minute: calendar.component(.minute, from: date),
            period: hour24 < 12 ? .am : .pm)
    }

    static func settingTime(hour24: Int, minute: Int, on date: Date, calendar: Calendar = .current) -> Date {
        settingTime(hour24: hour24, minute: minute, second: 0, on: date, calendar: calendar)
    }

    static func settingTime(
        hour12: Int,
        minute: Int,
        period: TaskifyTimePeriod,
        on date: Date,
        calendar: Calendar = .current
    ) -> Date {
        let clampedHour = min(max(hour12, 1), 12)
        let hour24: Int
        switch (clampedHour, period) {
        case (12, .am): hour24 = 0
        case (12, .pm): hour24 = 12
        case (_, .am): hour24 = clampedHour
        case (_, .pm): hour24 = clampedHour + 12
        }
        return settingTime(hour24: hour24, minute: minute, on: date, calendar: calendar)
    }

    static func applyingPreset(_ preset: TaskifyTimePreset, to date: Date, calendar: Calendar = .current) -> Date {
        settingTime(hour24: preset.hour24, minute: preset.minute, on: date, calendar: calendar)
    }

    static func matchingPreset(for date: Date, calendar: Calendar = .current) -> TaskifyTimePreset? {
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        return TaskifyTimePreset.allCases.first { $0.hour24 == hour && $0.minute == minute }
    }

    static func steppingHour(by delta: Int, on date: Date, calendar: Calendar = .current) -> Date {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hour = positiveModulo((components.hour ?? 0) + delta % 24, modulus: 24)
        return settingTime(hour24: hour, minute: components.minute ?? 0, on: date, calendar: calendar)
    }

    static func steppingMinute(by delta: Int, on date: Date, calendar: Calendar = .current) -> Date {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let currentMinute = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let minuteOfDay = positiveModulo(currentMinute + delta % (24 * 60), modulus: 24 * 60)
        return settingTime(
            hour24: minuteOfDay / 60,
            minute: minuteOfDay % 60,
            on: date,
            calendar: calendar)
    }

    static func settingPeriod(_ period: TaskifyTimePeriod, on date: Date, calendar: Calendar = .current) -> Date {
        let components = clockComponents(from: date, calendar: calendar)
        return settingTime(
            hour12: components.hour12,
            minute: components.minute,
            period: period,
            on: date,
            calendar: calendar)
    }

    static func togglingPeriod(on date: Date, calendar: Calendar = .current) -> Date {
        let period = clockComponents(from: date, calendar: calendar).period
        return settingPeriod(period.toggled, on: date, calendar: calendar)
    }

    static func formatDateTrigger(
        _ date: Date,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> String {
        let template = calendar.component(.year, from: date) == calendar.component(.year, from: referenceDate)
            ? "EEEMMMd"
            : "yEEEMMMd"
        let formatter = makeDateFormatter(calendar: calendar, locale: locale)
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    static func formatDateTimeTrigger(
        _ date: Date,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> String {
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: referenceDate)
        let dateFormatter = makeDateFormatter(calendar: calendar, locale: locale)
        dateFormatter.setLocalizedDateFormatFromTemplate(sameYear ? "MMMd" : "yMMMd")

        let timeFormatter = makeDateFormatter(calendar: calendar, locale: locale)
        timeFormatter.dateStyle = .none
        timeFormatter.timeStyle = .short
        return "\(dateFormatter.string(from: date)) · \(timeFormatter.string(from: date))"
    }

    static func formatMonthYear(
        _ month: Date,
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> String {
        let formatter = makeDateFormatter(calendar: calendar, locale: locale)
        formatter.setLocalizedDateFormatFromTemplate("yMMMM")
        return formatter.string(from: month)
    }

    private static func settingTime(
        hour24: Int,
        minute: Int,
        second: Int,
        on date: Date,
        calendar: Calendar
    ) -> Date {
        let hour = min(max(hour24, 0), 23)
        let minute = min(max(minute, 0), 59)
        let second = min(max(second, 0), 59)

        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let components = DateComponents(
            year: day.year,
            month: day.month,
            day: day.day,
            hour: hour,
            minute: minute,
            second: second)

        if let result = calendar.date(from: components) {
            return result
        }
        return calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: second,
            of: date,
            matchingPolicy: .nextTimePreservingSmallerComponents
        ) ?? calendar.startOfDay(for: date)
    }

    private static func positiveModulo(_ value: Int, modulus: Int) -> Int {
        let remainder = value % modulus
        return remainder < 0 ? remainder + modulus : remainder
    }

    private static func makeDateFormatter(calendar: Calendar, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        return formatter
    }
}
