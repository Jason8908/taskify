import Foundation

enum ReminderSnoozePreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case in15Minutes
    case in1Hour
    case tomorrowMorning9AM

    var id: String { rawValue }

    var title: String {
        switch self {
        case .in15Minutes: "15 min"
        case .in1Hour: "1 hour"
        case .tomorrowMorning9AM: "Tomorrow 9 AM"
        }
    }

    func targetDate(from referenceDate: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .in15Minutes:
            return calendar.date(byAdding: .minute, value: 15, to: referenceDate)
                ?? referenceDate.addingTimeInterval(15 * 60)
        case .in1Hour:
            return calendar.date(byAdding: .hour, value: 1, to: referenceDate)
                ?? referenceDate.addingTimeInterval(60 * 60)
        case .tomorrowMorning9AM:
            let today = calendar.startOfDay(for: referenceDate)
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? referenceDate
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        }
    }
}
