import Foundation
import Testing
@testable import Taskify

private func taskTestDate(_ seconds: Int) -> Date {
    Date(timeIntervalSince1970: TimeInterval(seconds))
}

private func taskTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

@Suite("SQLiteTaskStore")
struct TaskStoreTests {
    @Test("create, fetch, update, and delete support the expected CRUD semantics")
    func crud() async throws {
        let database = try AppDatabase.inMemory()
        let createdAt = taskTestDate(1_700_000_000)
        let updatedAt = taskTestDate(1_700_000_100)
        let task = TaskItem(title: "Original", details: "Details", createdAt: createdAt)

        let created = try await database.tasks.create(task)
        #expect(created == task)
        #expect(try await database.tasks.fetch(id: task.id) == task)
        #expect(try await database.tasks.fetch(id: UUID()) == nil)

        var changed = task
        changed.title = "Updated"
        changed.details = "Changed details"
        let updated = try await database.tasks.update(changed, at: updatedAt)
        #expect(updated.title == "Updated")
        #expect(updated.details == "Changed details")
        #expect(updated.updatedAt == updatedAt)
        #expect(try await database.tasks.fetch(id: task.id) == updated)

        let missingID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        var missingTask = task
        missingTask.id = missingID
        do {
            _ = try await database.tasks.update(missingTask, at: updatedAt)
            Issue.record("Updating an unknown task should throw StoreError.notFound")
        } catch let error as StoreError {
            #expect(error == .notFound(missingID))
        } catch {
            Issue.record("Unexpected error updating an unknown task: \(error)")
        }

        try await database.tasks.delete(id: task.id)
        try await database.tasks.delete(id: task.id)
        try await database.tasks.delete(id: UUID())
        #expect(try await database.tasks.fetch(id: task.id) == nil)
    }

    @Test("setStatus manages completion timestamps and rejects an unknown task")
    func statusTransitions() async throws {
        let database = try AppDatabase.inMemory()
        let createdAt = taskTestDate(1_700_000_000)
        let inProgressAt = taskTestDate(1_700_000_100)
        let completedAt = taskTestDate(1_700_000_200)
        let repeatedAt = taskTestDate(1_700_000_300)
        let reopenedAt = taskTestDate(1_700_000_400)
        let task = TaskItem(title: "Transition", createdAt: createdAt)
        try await database.tasks.create(task)

        let inProgress = try await database.tasks.setStatus(.inProgress, for: task.id, at: inProgressAt)
        #expect(inProgress.status == .inProgress)
        #expect(inProgress.completedAt == nil)
        #expect(inProgress.updatedAt == inProgressAt)

        let completed = try await database.tasks.setStatus(.done, for: task.id, at: completedAt)
        #expect(completed.status == .done)
        #expect(completed.completedAt == completedAt)
        #expect(completed.updatedAt == completedAt)

        let completedAgain = try await database.tasks.setStatus(.done, for: task.id, at: repeatedAt)
        #expect(completedAgain.completedAt == completedAt)
        #expect(completedAgain.updatedAt == repeatedAt)

        let reopened = try await database.tasks.setStatus(.todo, for: task.id, at: reopenedAt)
        #expect(reopened.status == .todo)
        #expect(reopened.completedAt == nil)
        #expect(reopened.updatedAt == reopenedAt)

        let missingID = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!
        do {
            _ = try await database.tasks.setStatus(.done, for: missingID, at: reopenedAt)
            Issue.record("Changing status for an unknown task should throw StoreError.notFound")
        } catch let error as StoreError {
            #expect(error == .notFound(missingID))
        } catch {
            Issue.record("Unexpected error changing status for an unknown task: \(error)")
        }
    }

    @Test("all and active tasks use stable sort ordering with undated tasks last")
    func allAndActiveOrdering() async throws {
        let database = try AppDatabase.inMemory()
        let created = taskTestDate(1_700_000_000)
        let records = [
            TaskItem(title: "Undated", sortOrder: 0, createdAt: taskTestDate(1_700_000_050)),
            TaskItem(title: "Latest due", dueAt: taskTestDate(1_700_000_300), sortOrder: 0, createdAt: created),
            TaskItem(title: "Earliest due", dueAt: taskTestDate(1_700_000_100), sortOrder: 0, createdAt: created),
            TaskItem(title: "High sort order", dueAt: taskTestDate(1_700_000_050), sortOrder: -1, createdAt: created),
            TaskItem(title: "Active later sort", sortOrder: 1, createdAt: created),
            TaskItem(title: "Completed", status: .done, sortOrder: 0, createdAt: taskTestDate(1_700_000_025)),
            TaskItem(title: "In progress", status: .inProgress, sortOrder: 1, createdAt: taskTestDate(1_700_000_040)),
        ]
        for task in records {
            try await database.tasks.create(task)
        }

        let all = try await database.tasks.fetchAll()
        #expect(all.map(\.title) == ["High sort order", "Earliest due", "Latest due", "Completed", "Undated", "Active later sort", "In progress"])
        let active = try await database.tasks.fetchActive()
        #expect(active.map(\.title) == ["High sort order", "Earliest due", "Latest due", "Undated", "Active later sort", "In progress"])
        #expect(active.allSatisfy { $0.status != .done })
    }

    @Test("completed tasks are ordered by completion time descending")
    func completedOrdering() async throws {
        let database = try AppDatabase.inMemory()
        let created = taskTestDate(1_700_000_000)
        let latestCompletion = taskTestDate(1_700_000_300)
        let sharedCompletion = taskTestDate(1_700_000_200)
        let records = [
            TaskItem(title: "Older tie", status: .done, completedAt: sharedCompletion, createdAt: created, updatedAt: taskTestDate(1_700_000_050)),
            TaskItem(title: "Latest", status: .done, completedAt: latestCompletion, createdAt: created),
            TaskItem(title: "Newer tie", status: .done, completedAt: sharedCompletion, createdAt: created, updatedAt: taskTestDate(1_700_000_100)),
            TaskItem(title: "Active", createdAt: created),
        ]
        for task in records {
            try await database.tasks.create(task)
        }

        let completed = try await database.tasks.fetchCompleted()
        #expect(completed.map(\.title) == ["Latest", "Newer tie", "Older tie"])
    }

    @Test("overdue contains only unfinished tasks strictly before the as-of instant")
    func overdueBoundaries() async throws {
        let database = try AppDatabase.inMemory()
        let asOf = taskTestDate(1_700_000_100)
        let created = taskTestDate(1_700_000_000)
        let records = [
            TaskItem(title: "Before", dueAt: taskTestDate(1_700_000_099), createdAt: created),
            TaskItem(title: "At boundary", dueAt: asOf, createdAt: created),
            TaskItem(title: "After", dueAt: taskTestDate(1_700_000_101), createdAt: created),
            TaskItem(title: "No due date", createdAt: created),
            TaskItem(title: "Done before", status: .done, dueAt: taskTestDate(1_700_000_050), createdAt: created),
            TaskItem(title: "In progress before", status: .inProgress, dueAt: taskTestDate(1_700_000_075), createdAt: created),
        ]
        for task in records {
            try await database.tasks.create(task)
        }

        let overdue = try await database.tasks.fetchOverdue(asOf: asOf)
        #expect(overdue.map(\.title) == ["In progress before", "Before"])
    }

    @Test("due date and range queries use UTC half-open boundaries")
    func dueDateAndRangeBoundaries() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = taskTestCalendar()
        let start = taskTestDate(1_704_067_200) // 2024-01-01 00:00:00 UTC
        let end = start.addingTimeInterval(86_400)
        let created = start
        let records = [
            TaskItem(title: "Before", dueAt: start.addingTimeInterval(-1), createdAt: created),
            TaskItem(title: "At start", dueAt: start, createdAt: created),
            TaskItem(title: "Inside", dueAt: start.addingTimeInterval(1), createdAt: created),
            TaskItem(title: "At end minus one", dueAt: end.addingTimeInterval(-1), createdAt: created),
            TaskItem(title: "At end", dueAt: end, createdAt: created),
        ]
        for task in records {
            try await database.tasks.create(task)
        }

        let expected = ["At start", "Inside", "At end minus one"]
        #expect(try await database.tasks.fetchDueOn(date: start.addingTimeInterval(43_200), calendar: calendar).map(\.title) == expected)
        #expect(try await database.tasks.fetchDueIn(range: start..<end).map(\.title) == expected)
    }

    @Test("all and active observations emit initial and changed snapshots")
    func observations() async throws {
        let database = try AppDatabase.inMemory()
        var allIterator = database.tasks.observeAll().makeAsyncIterator()
        var activeIterator = database.tasks.observeActive().makeAsyncIterator()

        #expect(try #require(try await allIterator.next()).isEmpty)
        #expect(try #require(try await activeIterator.next()).isEmpty)

        let task = TaskItem(title: "Observed", createdAt: taskTestDate(1_700_000_000))
        try await database.tasks.create(task)
        #expect(try #require(try await allIterator.next()) == [task])
        #expect(try #require(try await activeIterator.next()) == [task])

        let completedAt = taskTestDate(1_700_000_100)
        var completed = task
        completed.status = .done
        completed.completedAt = completedAt
        completed.updatedAt = completedAt
        try await database.tasks.update(completed, at: completedAt)
        #expect(try #require(try await allIterator.next()) == [completed])
        #expect(try #require(try await activeIterator.next()).isEmpty)

        let replacementTask = TaskItem(title: "Observed replacement", createdAt: taskTestDate(1_700_000_200))
        try await database.tasks.create(replacementTask)
        #expect(try #require(try await allIterator.next()) == [completed, replacementTask])
        #expect(try #require(try await activeIterator.next()) == [replacementTask])

        try await database.tasks.delete(id: replacementTask.id)
        #expect(try #require(try await allIterator.next()) == [completed])
        #expect(try #require(try await activeIterator.next()).isEmpty)

        try await database.tasks.delete(id: task.id)
        #expect(try #require(try await allIterator.next()).isEmpty)
    }
}
