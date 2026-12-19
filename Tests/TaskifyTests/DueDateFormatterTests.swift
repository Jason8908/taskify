import Foundation
import Testing
@testable import Taskify

private func dueDateTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func dueDate(_ year: Int, _ month: Int, _ day: Int, calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day))!
}

@Suite("DueDateFormatter")
struct DueDateFormatterTests {
    @Test("formats nearby dates with relative labels and urgency")
    func relativeLabelsAndUrgency() {
        let calendar = dueDateTestCalendar()
        let now = dueDate(2026, 4, 24, calendar: calendar).addingTimeInterval(12 * 60 * 60)
        let locale = Locale(identifier: "en_US_POSIX")

        let today = DueDateFormatter.format(now, relativeTo: now, calendar: calendar, locale: locale)
        #expect(today.text == "Today")
        #expect(today.urgency == .today)
        #expect(!today.isOverdue)

        let tomorrow = DueDateFormatter.format(
            dueDate(2026, 4, 25, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(tomorrow.text == "Tomorrow")
        #expect(tomorrow.urgency == .upcoming)

        let yesterday = DueDateFormatter.format(
            dueDate(2026, 4, 23, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(yesterday.text == "Yesterday")
        #expect(yesterday.urgency == .overdue)
        #expect(yesterday.isOverdue)

        let olderDate = dueDate(2026, 4, 20, calendar: calendar)
        let older = DueDateFormatter.format(olderDate, relativeTo: now, calendar: calendar, locale: locale)
        #expect(older.text == "Apr 20")
        #expect(older.urgency == .overdue)
    }

    @Test("formats dates with years when needed and never marks completed tasks overdue")
    func calendarYearAndCompletedUrgency() {
        let calendar = dueDateTestCalendar()
        let now = dueDate(2026, 4, 24, calendar: calendar)
        let locale = Locale(identifier: "en_US_POSIX")

        let sameYear = DueDateFormatter.format(
            dueDate(2026, 5, 3, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(sameYear.text == "May 3")
        #expect(sameYear.urgency == .upcoming)

        let nextYear = DueDateFormatter.format(
            dueDate(2027, 1, 5, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(nextYear.text == "Jan 5, 2027")
        #expect(nextYear.urgency == .upcoming)

        let completed = DueDateFormatter.format(
            dueDate(2026, 1, 5, calendar: calendar),
            isCompleted: true,
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(completed.urgency == .neutral)
        #expect(!completed.isOverdue)
    }

    @Test("display style declutters overdue, upcoming, and completed dates")
    func displayStyles() {
        let calendar = dueDateTestCalendar()
        let now = dueDate(2026, 4, 24, calendar: calendar)
        let locale = Locale(identifier: "en_US_POSIX")

        let yesterday = DueDateFormatter.format(
            dueDate(2026, 4, 23, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        let older = DueDateFormatter.format(
            dueDate(2026, 4, 20, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(yesterday.displayStyle == .overduePill)
        #expect(older.displayStyle == .overduePill)

        let today = DueDateFormatter.format(now, relativeTo: now, calendar: calendar, locale: locale)
        #expect(today.displayStyle == .todayPill)

        let tomorrow = DueDateFormatter.format(
            dueDate(2026, 4, 25, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        let futureSameYear = DueDateFormatter.format(
            dueDate(2026, 5, 3, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        let futureNextYear = DueDateFormatter.format(
            dueDate(2027, 1, 5, calendar: calendar),
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(tomorrow.displayStyle == .inlinePlain)
        #expect(futureSameYear.displayStyle == .inlinePlain)
        #expect(futureNextYear.displayStyle == .inlinePlain)

        let completedPast = DueDateFormatter.format(
            dueDate(2026, 4, 23, calendar: calendar),
            isCompleted: true,
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        let completedToday = DueDateFormatter.format(
            now,
            isCompleted: true,
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        let completedFuture = DueDateFormatter.format(
            dueDate(2026, 4, 25, calendar: calendar),
            isCompleted: true,
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        #expect(completedPast.displayStyle == .inlinePlain)
        #expect(completedToday.displayStyle == .inlinePlain)
        #expect(completedFuture.displayStyle == .inlinePlain)
    }

    @Test("end of day lies inside its calendar day half-open range")
    func endOfDayBoundary() {
        let calendar = dueDateTestCalendar()
        let date = dueDate(2026, 4, 24, calendar: calendar).addingTimeInterval(16 * 60 * 60)
        let start = calendar.startOfDay(for: date)
        let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: start)!
        let end = DueDateFormatter.endOfDay(for: date, calendar: calendar)

        #expect(end == startOfNextDay.addingTimeInterval(-1))
        #expect((start..<startOfNextDay).contains(end))
    }
}
