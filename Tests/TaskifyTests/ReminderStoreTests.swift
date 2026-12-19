import Foundation
import Testing
@testable import Taskify

private func reminderTestDate(_ seconds: Int) -> Date {
    Date(timeIntervalSince1970: TimeInterval(seconds))
}

private func reminderTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

@Suite("SQLiteReminderStore")
struct ReminderStoreTests {
    @Test("create, fetch, update, and delete reminders")
    func crud() async throws {
        let database = try AppDatabase.inMemory()
        let createdAt = reminderTestDate(1_700_000_000)
        let reminder = Reminder(title: "Original", remindAt: reminderTestDate(1_700_000_100), createdAt: createdAt)

        #expect(try await database.reminders.create(reminder) == reminder)
        #expect(try await database.reminders.fetch(id: reminder.id) == reminder)
        #expect(try await database.reminders.fetch(id: UUID()) == nil)

        var changed = reminder
        changed.title = "Updated"
        changed.remindAt = reminderTestDate(1_700_000_200)
        let updated = try await database.reminders.update(changed)
        #expect(updated.title == "Updated")
        #expect(updated.remindAt == reminderTestDate(1_700_000_200))
        #expect(try await database.reminders.fetch(id: reminder.id) == updated)

        let missingID = UUID(uuidString: "00000000-0000-0000-0000-000000000005")!
        var missingReminder = reminder
        missingReminder.id = missingID
        do {
            _ = try await database.reminders.update(missingReminder)
            Issue.record("Updating an unknown reminder should throw StoreError.notFound")
        } catch let error as StoreError {
            #expect(error == .notFound(missingID))
        } catch {
            Issue.record("Unexpected error updating an unknown reminder: \(error)")
        }

        try await database.reminders.delete(id: reminder.id)
        #expect(try await database.reminders.fetch(id: reminder.id) == nil)
    }

    @Test("markFired and dismiss update reminders and reject unknown IDs")
    func stateChanges() async throws {
        let database = try AppDatabase.inMemory()
        let reminder = Reminder(
            title: "State changes",
            remindAt: reminderTestDate(1_700_000_100),
            createdAt: reminderTestDate(1_700_000_000))
        try await database.reminders.create(reminder)

        let firedAt = reminderTestDate(1_700_000_200)
        let fired = try await database.reminders.markFired(id: reminder.id, at: firedAt)
        #expect(fired.firedAt == firedAt)
        #expect(try await database.reminders.fetch(id: reminder.id) == fired)

        let dismissed = try await database.reminders.dismiss(id: reminder.id)
        #expect(dismissed.isDismissed)
        #expect(dismissed.firedAt == firedAt)
        #expect(try await database.reminders.fetch(id: reminder.id) == dismissed)

        let missingID = UUID(uuidString: "00000000-0000-0000-0000-000000000006")!
        do {
            _ = try await database.reminders.markFired(id: missingID, at: firedAt)
            Issue.record("Marking an unknown reminder fired should throw StoreError.notFound")
        } catch let error as StoreError {
            #expect(error == .notFound(missingID))
        } catch {
            Issue.record("Unexpected error marking an unknown reminder fired: \(error)")
        }
        do {
            _ = try await database.reminders.dismiss(id: missingID)
            Issue.record("Dismissing an unknown reminder should throw StoreError.notFound")
        } catch let error as StoreError {
            #expect(error == .notFound(missingID))
        } catch {
            Issue.record("Unexpected error dismissing an unknown reminder: \(error)")
        }
    }

    @Test("upcoming returns only undismissed and unfired reminders at or after the boundary")
    func upcomingBoundaries() async throws {
        let database = try AppDatabase.inMemory()
        let asOf = reminderTestDate(1_700_000_100)
        let created = reminderTestDate(1_700_000_000)
        let reminders = [
            Reminder(title: "Past", remindAt: reminderTestDate(1_700_000_099), createdAt: created),
            Reminder(title: "At boundary", remindAt: asOf, createdAt: created),
            Reminder(title: "Future", remindAt: reminderTestDate(1_700_000_200), createdAt: created),
            Reminder(title: "Dismissed", remindAt: reminderTestDate(1_700_000_150), isDismissed: true, createdAt: created),
            Reminder(title: "Fired", remindAt: reminderTestDate(1_700_000_175), firedAt: reminderTestDate(1_700_000_180), createdAt: created),
        ]
        for reminder in reminders {
            try await database.reminders.create(reminder)
        }

        let upcoming = try await database.reminders.fetchUpcoming(asOf: asOf)
        #expect(upcoming.map(\.title) == ["At boundary", "Future"])
    }

    @Test("date and range queries use UTC half-open boundaries and task results are ordered")
    func dateRangeAndTaskQueries() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = reminderTestCalendar()
        let start = reminderTestDate(1_704_067_200) // 2024-01-01 00:00:00 UTC
        let end = start.addingTimeInterval(86_400)
        let task = TaskItem(title: "Linked task", createdAt: start)
        try await database.tasks.create(task)

        let before = Reminder(title: "Before", remindAt: start.addingTimeInterval(-1), createdAt: start)
        let atStart = Reminder(taskId: task.id, title: "At start", remindAt: start, createdAt: start)
        let firstOnDay = Reminder(taskId: task.id, title: "First on day", remindAt: start.addingTimeInterval(10), createdAt: start)
        let sameTimeOlder = Reminder(taskId: task.id, title: "Older tie", remindAt: start.addingTimeInterval(20), createdAt: start.addingTimeInterval(1))
        let sameTimeNewer = Reminder(taskId: task.id, title: "Newer tie", remindAt: start.addingTimeInterval(20), createdAt: start.addingTimeInterval(2))
        let lastOnDay = Reminder(title: "Last on day", remindAt: end.addingTimeInterval(-1), createdAt: start)
        let atEnd = Reminder(taskId: task.id, title: "At end", remindAt: end, createdAt: start)
        for reminder in [before, atStart, firstOnDay, sameTimeOlder, sameTimeNewer, lastOnDay, atEnd] {
            try await database.reminders.create(reminder)
        }

        let expectedDay = ["At start", "First on day", "Older tie", "Newer tie", "Last on day"]
        #expect(try await database.reminders.fetchForDate(date: start.addingTimeInterval(43_200), calendar: calendar).map(\.title) == expectedDay)
        #expect(try await database.reminders.fetchInRange(range: start..<end).map(\.title) == expectedDay)
        #expect(try await database.reminders.fetchForTask(taskId: task.id).map(\.title) == ["At start", "First on day", "Older tie", "Newer tie", "At end"])
        #expect(try await database.reminders.fetchForTask(taskId: UUID()).isEmpty)
    }

    @Test("all, upcoming, date, and task observations emit initial and changed snapshots")
    func observations() async throws {
        let database = try AppDatabase.inMemory()
        let asOf = reminderTestDate(1_700_000_000)
        let calendar = reminderTestCalendar()
        let task = TaskItem(title: "Observed task", createdAt: asOf)
        try await database.tasks.create(task)

        var allIterator = database.reminders.observeAll().makeAsyncIterator()
        var upcomingIterator = database.reminders.observeUpcoming(asOf: asOf).makeAsyncIterator()
        var dateIterator = database.reminders.observeForDate(date: asOf, calendar: calendar).makeAsyncIterator()
        var taskIterator = database.reminders.observeForTask(taskId: task.id).makeAsyncIterator()

        #expect(try #require(try await allIterator.next()).isEmpty)
        #expect(try #require(try await upcomingIterator.next()).isEmpty)
        #expect(try #require(try await dateIterator.next()).isEmpty)
        #expect(try #require(try await taskIterator.next()).isEmpty)

        let reminder = Reminder(
            taskId: task.id,
            title: "Observed reminder",
            remindAt: asOf.addingTimeInterval(60),
            createdAt: asOf)
        try await database.reminders.create(reminder)

        #expect(try #require(try await allIterator.next()) == [reminder])
        #expect(try #require(try await upcomingIterator.next()) == [reminder])
        #expect(try #require(try await dateIterator.next()) == [reminder])
        #expect(try #require(try await taskIterator.next()) == [reminder])
    }
}
