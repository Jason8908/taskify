import Foundation
import Testing
@testable import Taskify

private func datePickerTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func datePickerDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    _ hour: Int = 0,
    _ minute: Int = 0,
    _ second: Int = 0,
    calendar: Calendar
) -> Date {
    calendar.date(from: DateComponents(
        year: year,
        month: month,
        day: day,
        hour: hour,
        minute: minute,
        second: second))!
}

private func expectDate(
    _ date: Date,
    year: Int,
    month: Int,
    day: Int,
    hour: Int,
    minute: Int,
    second: Int = 0,
    calendar: Calendar
) {
    #expect(calendar.component(.year, from: date) == year)
    #expect(calendar.component(.month, from: date) == month)
    #expect(calendar.component(.day, from: date) == day)
    #expect(calendar.component(.hour, from: date) == hour)
    #expect(calendar.component(.minute, from: date) == minute)
    #expect(calendar.component(.second, from: date) == second)
}

@Suite("TaskifyDatePickerHelpers")
struct TaskifyDatePickerTests {
    @Test("time periods and presets expose their display values")
    func periodAndPresetValues() {
        #expect(TaskifyTimePeriod.am.title == "AM")
        #expect(TaskifyTimePeriod.pm.title == "PM")
        #expect(TaskifyTimePeriod.am.toggled == .pm)
        #expect(TaskifyTimePeriod.pm.toggled == .am)

        #expect(TaskifyTimePreset.morning.id == "morning")
        #expect(TaskifyTimePreset.morning.title == "9:00 AM")
        #expect(TaskifyTimePreset.morning.shortTitle == "9 AM")
        #expect(TaskifyTimePreset.morning.hour24 == 9)
        #expect(TaskifyTimePreset.morning.minute == 0)
        #expect(TaskifyTimePreset.noon.title == "12:00 PM")
        #expect(TaskifyTimePreset.noon.shortTitle == "12 PM")
        #expect(TaskifyTimePreset.noon.hour24 == 12)
        #expect(TaskifyTimePreset.noon.minute == 0)
        #expect(TaskifyTimePreset.afternoon.title == "3:00 PM")
        #expect(TaskifyTimePreset.afternoon.shortTitle == "3 PM")
        #expect(TaskifyTimePreset.afternoon.hour24 == 15)
        #expect(TaskifyTimePreset.afternoon.minute == 0)
        #expect(TaskifyTimePreset.evening.title == "6:00 PM")
        #expect(TaskifyTimePreset.evening.shortTitle == "6 PM")
        #expect(TaskifyTimePreset.evening.hour24 == 18)
        #expect(TaskifyTimePreset.evening.minute == 0)
    }

    @Test("selecting a calendar day preserves time across month, year, and leap-day boundaries")
    func selectingCalendarDayPreservesTime() {
        let calendar = datePickerTestCalendar()
        let current = datePickerDate(2026, 12, 31, 23, 17, 42, calendar: calendar)
        let leapDay = datePickerDate(2024, 2, 29, calendar: calendar)
        let result = TaskifyDatePickerHelpers.selectingCalendarDay(
            leapDay,
            preservingTimeFrom: current,
            calendar: calendar)
        expectDate(result, year: 2024, month: 2, day: 29, hour: 23, minute: 17, second: 42, calendar: calendar)

        let nextYear = datePickerDate(2027, 1, 1, calendar: calendar)
        let fromLeapDay = datePickerDate(2024, 2, 29, 0, 4, 9, calendar: calendar)
        let nextYearResult = TaskifyDatePickerHelpers.selectingCalendarDay(
            nextYear,
            preservingTimeFrom: fromLeapDay,
            calendar: calendar)
        expectDate(nextYearResult, year: 2027, month: 1, day: 1, hour: 0, minute: 4, second: 9, calendar: calendar)
    }

    @Test("clock components and time setting handle midnight, noon, morning, and evening")
    func clockComponentsAndSettingTime() {
        let calendar = datePickerTestCalendar()
        let day = datePickerDate(2026, 12, 18, calendar: calendar)
        let examples: [(date: Date, hour12: Int, minute: Int, period: TaskifyTimePeriod, hour24: Int, formattedMinute: String)] = [
            (datePickerDate(2026, 12, 18, 0, 0, calendar: calendar), 12, 0, .am, 0, "00"),
            (datePickerDate(2026, 12, 18, 12, 0, calendar: calendar), 12, 0, .pm, 12, "00"),
            (datePickerDate(2026, 12, 18, 9, 5, calendar: calendar), 9, 5, .am, 9, "05"),
            (datePickerDate(2026, 12, 18, 23, 59, calendar: calendar), 11, 59, .pm, 23, "59"),
        ]

        for example in examples {
            let clock = TaskifyDatePickerHelpers.clockComponents(from: example.date, calendar: calendar)
            #expect(clock.hour12 == example.hour12)
            #expect(clock.minute == example.minute)
            #expect(clock.period == example.period)
            #expect(clock.hour24 == example.hour24)
            #expect(clock.formattedHour == String(example.hour12))
            #expect(clock.formattedMinute == example.formattedMinute)

            let restored = TaskifyDatePickerHelpers.settingTime(
                hour12: example.hour12,
                minute: example.minute,
                period: example.period,
                on: day,
                calendar: calendar)
            #expect(restored == example.date)
        }

        let midnight = TaskifyDatePickerHelpers.settingTime(hour24: 0, minute: 0, on: day, calendar: calendar)
        let noon = TaskifyDatePickerHelpers.settingTime(hour24: 12, minute: 0, on: day, calendar: calendar)
        let morning = TaskifyDatePickerHelpers.settingTime(hour12: 9, minute: 5, period: .am, on: day, calendar: calendar)
        let evening = TaskifyDatePickerHelpers.settingTime(hour12: 11, minute: 59, period: .pm, on: day, calendar: calendar)
        expectDate(midnight, year: 2026, month: 12, day: 18, hour: 0, minute: 0, calendar: calendar)
        expectDate(noon, year: 2026, month: 12, day: 18, hour: 12, minute: 0, calendar: calendar)
        expectDate(morning, year: 2026, month: 12, day: 18, hour: 9, minute: 5, calendar: calendar)
        expectDate(evening, year: 2026, month: 12, day: 18, hour: 23, minute: 59, calendar: calendar)

        let clamped = TaskifyDatePickerHelpers.settingTime(hour24: 24, minute: 60, on: day, calendar: calendar)
        expectDate(clamped, year: 2026, month: 12, day: 18, hour: 23, minute: 59, calendar: calendar)
        let clamped12Hour = TaskifyDatePickerHelpers.settingTime(hour12: 0, minute: -1, period: .am, on: day, calendar: calendar)
        expectDate(clamped12Hour, year: 2026, month: 12, day: 18, hour: 1, minute: 0, calendar: calendar)
    }

    @Test("stepping hours crosses AM and PM and wraps within the same calendar day")
    func steppingHourBoundaries() {
        let calendar = datePickerTestCalendar()
        let examples: [(start: Date, delta: Int, hour: Int, minute: Int)] = [
            (datePickerDate(2026, 12, 18, 11, 30, calendar: calendar), 1, 12, 30),
            (datePickerDate(2026, 12, 18, 12, 30, calendar: calendar), 1, 13, 30),
            (datePickerDate(2026, 12, 18, 12, 30, calendar: calendar), -1, 11, 30),
            (datePickerDate(2026, 12, 18, 23, 30, calendar: calendar), 1, 0, 30),
            (datePickerDate(2026, 12, 18, 0, 15, calendar: calendar), -1, 23, 15),
            (datePickerDate(2026, 12, 18, 9, 30, calendar: calendar), 27, 12, 30),
            (datePickerDate(2026, 12, 18, 9, 30, calendar: calendar), -27, 6, 30),
        ]

        for example in examples {
            let result = TaskifyDatePickerHelpers.steppingHour(by: example.delta, on: example.start, calendar: calendar)
            expectDate(result, year: 2026, month: 12, day: 18, hour: example.hour, minute: example.minute, calendar: calendar)
        }
    }

    @Test("stepping minutes crosses hour, noon, and midnight boundaries modulo one day")
    func steppingMinuteBoundaries() {
        let calendar = datePickerTestCalendar()
        let examples: [(start: Date, delta: Int, hour: Int, minute: Int)] = [
            (datePickerDate(2026, 12, 18, 10, 59, calendar: calendar), 1, 11, 0),
            (datePickerDate(2026, 12, 18, 12, 0, calendar: calendar), -1, 11, 59),
            (datePickerDate(2026, 12, 18, 11, 55, calendar: calendar), 5, 12, 0),
            (datePickerDate(2026, 12, 18, 12, 4, calendar: calendar), -5, 11, 59),
            (datePickerDate(2026, 12, 18, 23, 55, calendar: calendar), 5, 0, 0),
            (datePickerDate(2026, 12, 18, 0, 0, calendar: calendar), -5, 23, 55),
            (datePickerDate(2026, 12, 18, 11, 50, calendar: calendar), 15, 12, 5),
            (datePickerDate(2026, 12, 18, 12, 5, calendar: calendar), -15, 11, 50),
        ]

        for example in examples {
            let result = TaskifyDatePickerHelpers.steppingMinute(by: example.delta, on: example.start, calendar: calendar)
            expectDate(result, year: 2026, month: 12, day: 18, hour: example.hour, minute: example.minute, calendar: calendar)
        }
    }

    @Test("setting and toggling periods preserve the 12-hour clock and clear seconds")
    func settingAndTogglingPeriod() {
        let calendar = datePickerTestCalendar()
        let midnight = datePickerDate(2026, 12, 18, 0, 30, 45, calendar: calendar)
        let noon = datePickerDate(2026, 12, 18, 12, 30, 45, calendar: calendar)
        let morning = datePickerDate(2026, 12, 18, 9, 30, 45, calendar: calendar)
        let evening = datePickerDate(2026, 12, 18, 21, 30, 45, calendar: calendar)

        expectDate(TaskifyDatePickerHelpers.settingPeriod(.pm, on: midnight, calendar: calendar), year: 2026, month: 12, day: 18, hour: 12, minute: 30, calendar: calendar)
        expectDate(TaskifyDatePickerHelpers.settingPeriod(.am, on: noon, calendar: calendar), year: 2026, month: 12, day: 18, hour: 0, minute: 30, calendar: calendar)
        expectDate(TaskifyDatePickerHelpers.togglingPeriod(on: morning, calendar: calendar), year: 2026, month: 12, day: 18, hour: 21, minute: 30, calendar: calendar)
        expectDate(TaskifyDatePickerHelpers.togglingPeriod(on: evening, calendar: calendar), year: 2026, month: 12, day: 18, hour: 9, minute: 30, calendar: calendar)
        expectDate(TaskifyDatePickerHelpers.settingPeriod(.am, on: morning, calendar: calendar), year: 2026, month: 12, day: 18, hour: 9, minute: 30, calendar: calendar)
        expectDate(TaskifyDatePickerHelpers.settingPeriod(.pm, on: evening, calendar: calendar), year: 2026, month: 12, day: 18, hour: 21, minute: 30, calendar: calendar)
    }

    @Test("presets apply and match exact hour and minute on the same day")
    func presets() {
        let calendar = datePickerTestCalendar()
        let day = datePickerDate(2026, 12, 18, 17, 46, 22, calendar: calendar)
        let expected: [(TaskifyTimePreset, Int)] = [
            (.morning, 9),
            (.noon, 12),
            (.afternoon, 15),
            (.evening, 18),
        ]

        for (preset, hour) in expected {
            let applied = TaskifyDatePickerHelpers.applyingPreset(preset, to: day, calendar: calendar)
            expectDate(applied, year: 2026, month: 12, day: 18, hour: hour, minute: 0, calendar: calendar)
            #expect(TaskifyDatePickerHelpers.matchingPreset(for: applied, calendar: calendar) == preset)
        }

        let customMinute = datePickerDate(2026, 12, 18, 9, 15, calendar: calendar)
        #expect(TaskifyDatePickerHelpers.matchingPreset(for: customMinute, calendar: calendar) == nil)
    }

    @Test("date and date-time triggers format same and different years deterministically")
    func triggerFormatting() {
        let calendar = datePickerTestCalendar()
        let locale = Locale(identifier: "en_US_POSIX")
        let reference = datePickerDate(2026, 4, 24, calendar: calendar)
        let sameYear = datePickerDate(2026, 12, 18, 9, 0, calendar: calendar)
        let differentYear = datePickerDate(2027, 1, 5, 9, 0, calendar: calendar)

        #expect(TaskifyDatePickerHelpers.formatDateTrigger(
            sameYear,
            referenceDate: reference,
            calendar: calendar,
            locale: locale) == "Fri, Dec 18")
        #expect(TaskifyDatePickerHelpers.formatDateTrigger(
            differentYear,
            referenceDate: reference,
            calendar: calendar,
            locale: locale) == "Tue, Jan 5, 2027")

        let sameYearTime = shortTime(differentDate: sameYear, calendar: calendar, locale: locale)
        let differentYearTime = shortTime(differentDate: differentYear, calendar: calendar, locale: locale)
        #expect(TaskifyDatePickerHelpers.formatDateTimeTrigger(
            sameYear,
            referenceDate: reference,
            calendar: calendar,
            locale: locale) == "Dec 18 · \(sameYearTime)")
        #expect(TaskifyDatePickerHelpers.formatDateTimeTrigger(
            differentYear,
            referenceDate: reference,
            calendar: calendar,
            locale: locale) == "Jan 5, 2027 · \(differentYearTime)")

        #expect(TaskifyDatePickerHelpers.formatMonthYear(
            sameYear,
            calendar: calendar,
            locale: locale) == "December 2026")
    }

    @Test("setting an unavailable daylight-saving time advances safely within the date")
    func daylightSavingGap() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let gapDay = datePickerDate(2026, 3, 8, calendar: calendar)
        let gapTime = TaskifyDatePickerHelpers.settingTime(hour24: 2, minute: 30, on: gapDay, calendar: calendar)
        #expect(calendar.component(.day, from: gapTime) == 8)
        #expect(calendar.component(.hour, from: gapTime) == 3)
        #expect(calendar.component(.minute, from: gapTime) == 30)
    }
}

private func shortTime(differentDate date: Date, calendar: Calendar, locale: Locale) -> String {
    let formatter = DateFormatter()
    formatter.calendar = calendar
    formatter.timeZone = calendar.timeZone
    formatter.locale = locale
    formatter.dateStyle = .none
    formatter.timeStyle = .short
    return formatter.string(from: date)
}
