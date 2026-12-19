import Foundation
import Testing
@testable import Taskify

private func reminderDraftCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func reminderDraftDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    hour: Int = 0,
    minute: Int = 0,
    second: Int = 0,
    calendar: Calendar
) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}

@Suite("QuickAddReminderDraft")
struct QuickAddReminderDraftTests {
    @Test("empty and whitespace titles cannot submit")
    func titleValidation() {
        #expect(!QuickAddReminderDraft().canSubmit)
        #expect(!QuickAddReminderDraft(title: " \n\t ").canSubmit)
        #expect(QuickAddReminderDraft(title: "  Remember  ").trimmedTitle == "Remember")
        #expect(throws: QuickAddError.emptyTitle) {
            try QuickAddReminderDraft(title: " \n ").makeReminder()
        }
    }

    @Test("preset dates resolve relative to now across today boundaries")
    func presetDates() {
        let calendar = reminderDraftCalendar()
        let morning = reminderDraftDate(2026, 4, 24, hour: 8, calendar: calendar)
        let evening = reminderDraftDate(2026, 4, 24, hour: 18, calendar: calendar)
        let late = reminderDraftDate(2026, 4, 24, hour: 21, calendar: calendar)
        let tomorrow9 = reminderDraftDate(2026, 4, 25, hour: 9, calendar: calendar)
        let today17 = reminderDraftDate(2026, 4, 24, hour: 17, calendar: calendar)
        let today20 = reminderDraftDate(2026, 4, 24, hour: 20, calendar: calendar)

        #expect(QuickAddReminderDraft(preset: .in1Hour).resolvedRemindAt(relativeTo: morning, calendar: calendar) == morning.addingTimeInterval(3600))
        #expect(QuickAddReminderDraft(preset: .laterToday).resolvedRemindAt(relativeTo: morning, calendar: calendar) == today17)
        #expect(QuickAddReminderDraft(preset: .laterToday).resolvedRemindAt(relativeTo: evening, calendar: calendar) == today20)
        #expect(QuickAddReminderDraft(preset: .laterToday).resolvedRemindAt(relativeTo: late, calendar: calendar) == tomorrow9)
        #expect(QuickAddReminderDraft(preset: .tomorrowMorning).resolvedRemindAt(relativeTo: morning, calendar: calendar) == tomorrow9)
        let custom = reminderDraftDate(2026, 4, 27, hour: 14, calendar: calendar)
        #expect(QuickAddReminderDraft(preset: .custom, customDate: custom).resolvedRemindAt(relativeTo: morning, calendar: calendar) == custom)
        #expect(QuickAddReminderPreset.allCases.map(\.title) == ["In 1h", "Later Today", "Tomorrow 9 AM", "Custom"])
    }

    @Test("forDate selects 9 AM and moves past same-day morning picks forward")
    func initialDate() {
        let calendar = reminderDraftCalendar()
        let nowBeforeNine = reminderDraftDate(2026, 4, 24, hour: 8, minute: 30, calendar: calendar)
        let nowAfterNine = reminderDraftDate(2026, 4, 24, hour: 10, calendar: calendar)
        let date = reminderDraftDate(2026, 4, 24, hour: 16, calendar: calendar)
        let taskId = UUID()

        let beforeNine = QuickAddReminderDraft.forDate(date, taskId: taskId, now: nowBeforeNine, calendar: calendar)
        #expect(beforeNine.preset == .custom)
        #expect(beforeNine.customDate == reminderDraftDate(2026, 4, 24, hour: 9, calendar: calendar))
        #expect(beforeNine.taskId == taskId)

        let afterNine = QuickAddReminderDraft.forDate(date, now: nowAfterNine, calendar: calendar)
        #expect(afterNine.customDate == nowAfterNine.addingTimeInterval(3600))

        let anotherDay = reminderDraftDate(2026, 4, 25, hour: 18, calendar: calendar)
        #expect(QuickAddReminderDraft.forDate(anotherDay, now: nowAfterNine, calendar: calendar).customDate ==
            reminderDraftDate(2026, 4, 25, hour: 9, calendar: calendar))
    }

    @Test("creates and persists reminders with optional task links and requests authorization on submit")
    @MainActor
    func persistenceAndAuthorization() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = reminderDraftCalendar()
        let now = reminderDraftDate(2026, 4, 24, hour: 12, calendar: calendar)
        let task = TaskItem(title: "Linked task", createdAt: now)
        try await database.tasks.create(task)
        let linkedDraft = QuickAddReminderDraft(title: "  Call back ", taskId: task.id)
        let linked = try await linkedDraft.submit(to: database.reminders, now: now, calendar: calendar)
        #expect(linked.title == "Call back")
        #expect(linked.taskId == task.id)
        #expect(linked.remindAt == now.addingTimeInterval(3600))
        #expect(try await database.reminders.fetch(id: linked.id) == linked)

        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now },
            calendar: calendar)
        let standaloneDraft = QuickAddReminderDraft(title: "Standalone", preset: .tomorrowMorning)
        let standalone = try await standaloneDraft.submit(
            to: database.reminders,
            coordinator: coordinator,
            now: now,
            calendar: calendar)
        #expect(standalone.taskId == nil)
        #expect(standalone.remindAt == reminderDraftDate(2026, 4, 25, hour: 9, calendar: calendar))
        #expect(try await database.reminders.fetch(id: standalone.id) == standalone)
        #expect(await client.authorizationRequests() == 1)
    }

    @Test("snooze presets use calendar arithmetic across midnight and month boundaries")
    func snoozeTargets() {
        let calendar = reminderDraftCalendar()
        let lateApril = reminderDraftDate(2026, 4, 30, hour: 23, minute: 55, calendar: calendar)
        #expect(ReminderSnoozePreset.in15Minutes.targetDate(from: lateApril, calendar: calendar) ==
            reminderDraftDate(2026, 5, 1, hour: 0, minute: 10, calendar: calendar))
        #expect(ReminderSnoozePreset.in1Hour.targetDate(from: lateApril, calendar: calendar) ==
            reminderDraftDate(2026, 5, 1, hour: 0, minute: 55, calendar: calendar))
        #expect(ReminderSnoozePreset.tomorrowMorning9AM.targetDate(from: lateApril, calendar: calendar) ==
            reminderDraftDate(2026, 5, 1, hour: 9, calendar: calendar))
    }
}
