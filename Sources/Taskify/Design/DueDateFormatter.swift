import Foundation

enum DueDateDisplayStyle: Equatable, Hashable, Sendable {
    case overduePill
    case todayPill
    case inlinePlain
}

enum DueDateUrgency: Equatable, Hashable, Sendable {
    case overdue
    case today
    case upcoming
    case neutral

    var displayStyle: DueDateDisplayStyle {
        switch self {
        case .overdue: .overduePill
        case .today: .todayPill
        case .upcoming, .neutral: .inlinePlain
        }
    }
}

struct FormattedDueDate: Equatable, Hashable, Sendable {
    let text: String
    let urgency: DueDateUrgency

    var isOverdue: Bool { urgency == .overdue }
    var displayStyle: DueDateDisplayStyle { urgency.displayStyle }
}

enum DueDateFormatter {
    static func endOfDay(for date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: date))!
            .addingTimeInterval(-1)
    }

    static func format(
        _ date: Date,
        isCompleted: Bool = false,
        relativeTo now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> FormattedDueDate {
        let nowStart = calendar.startOfDay(for: now)
        let dateStart = calendar.startOfDay(for: date)
        let dayDelta = calendar.dateComponents([.day], from: nowStart, to: dateStart).day ?? 0

        let text: String
        switch dayDelta {
        case 0:
            text = "Today"
        case 1:
            text = "Tomorrow"
        case -1:
            text = "Yesterday"
        default:
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = locale
            let nowYear = calendar.component(.year, from: now)
            let dateYear = calendar.component(.year, from: date)
            formatter.setLocalizedDateFormatFromTemplate(nowYear == dateYear ? "MMMd" : "yMMMd")
            text = formatter.string(from: date)
        }

        let urgency: DueDateUrgency
        if isCompleted {
            urgency = .neutral
        } else if dayDelta < 0 {
            urgency = .overdue
        } else if dayDelta == 0 {
            urgency = .today
        } else {
            urgency = .upcoming
        }

        return FormattedDueDate(text: text, urgency: urgency)
    }
}
