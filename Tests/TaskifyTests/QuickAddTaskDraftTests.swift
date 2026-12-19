import Foundation
import Testing
@testable import Taskify

private func quickAddTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func quickAddTestDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

@Suite("QuickAddTaskDraft")
struct QuickAddTaskDraftTests {
    @Test("empty and whitespace-only titles cannot be submitted")
    func invalidTitles() {
        let calendar = quickAddTestCalendar()
        let now = quickAddTestDate(2026, 4, 24, calendar: calendar)
        for title in ["", " \n\t "] {
            let draft = QuickAddTaskDraft(title: title)
            #expect(!draft.canSubmit)
            #expect(throws: QuickAddError.emptyTitle) {
                try draft.makeTaskItem(now: now, calendar: calendar)
            }
        }
    }

    @Test("task creation trims text and preserves the selected priority")
    func trimmingAndPriority() throws {
        let calendar = quickAddTestCalendar()
        let now = quickAddTestDate(2026, 4, 24, calendar: calendar)
        let draft = QuickAddTaskDraft(
            title: "  Finish report \n",
            details: "\n  Include the summary.  \t",
            priority: .high)

        #expect(draft.trimmedTitle == "Finish report")
        #expect(draft.trimmedDetails == "Include the summary.")
        #expect(draft.canSubmit)
        let task = try draft.makeTaskItem(now: now, calendar: calendar)
        #expect(task.title == "Finish report")
        #expect(task.details == "Include the summary.")
        #expect(task.status == .todo)
        #expect(task.priority == .high)
        #expect(task.dueAt == nil)
        #expect(task.createdAt == now)
        #expect(task.updatedAt == now)
    }

    @Test("due presets resolve to date-only deadlines")
    func duePresets() {
        let calendar = quickAddTestCalendar()
        let now = quickAddTestDate(2026, 4, 24, hour: 10, calendar: calendar)
        let custom = quickAddTestDate(2026, 5, 2, hour: 13, calendar: calendar)

        var draft = QuickAddTaskDraft(title: "Preset")
        #expect(draft.duePreset.title == "None")
        #expect(draft.resolvedDueDate(relativeTo: now, calendar: calendar) == nil)

        draft.duePreset = .today
        #expect(draft.duePreset.title == "Today")
        #expect(draft.resolvedDueDate(relativeTo: now, calendar: calendar) == DueDateFormatter.endOfDay(for: now, calendar: calendar))

        draft.duePreset = .tomorrow
        #expect(draft.duePreset.title == "Tomorrow")
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        #expect(draft.resolvedDueDate(relativeTo: now, calendar: calendar) == DueDateFormatter.endOfDay(for: tomorrow, calendar: calendar))

        draft.duePreset = .custom
        draft.customDueDate = custom
        #expect(draft.duePreset.title == "Pick Date")
        #expect(draft.resolvedDueDate(relativeTo: now, calendar: calendar) == DueDateFormatter.endOfDay(for: custom, calendar: calendar))
    }

    @Test("submit persists the task and today's deadline is not prematurely overdue")
    func submitPersistsTask() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = quickAddTestCalendar()
        let now = quickAddTestDate(2026, 4, 24, hour: 10, calendar: calendar)
        let draft = QuickAddTaskDraft(title: "Due today", duePreset: .today, priority: .medium)

        let created = try await draft.submit(to: database.tasks, now: now, calendar: calendar)
        #expect(created.title == "Due today")
        #expect(created.priority == .medium)
        #expect(try await database.tasks.fetch(id: created.id) == created)
        #expect(try await database.tasks.fetchOverdue(asOf: now).isEmpty)
        #expect(created.dueAt! > now)
    }
}
