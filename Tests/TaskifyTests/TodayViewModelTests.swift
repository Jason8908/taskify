import Foundation
import Testing
@testable import Taskify

private func todayViewModelTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func todayViewModelTestDate(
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

private func todayViewModelTestID(_ value: String) -> UUID {
    UUID(uuidString: value)!
}

@Suite("TodayViewModel")
struct TodayViewModelTests {
    @Test("observation publishes tasks and reminders and reacts to database changes")
    @MainActor
    func reactiveObservation() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let dueAt = DueDateFormatter.endOfDay(for: now, calendar: calendar)
        let task = TaskItem(title: "Initial", dueAt: dueAt, createdAt: now)
        let reminder = Reminder(title: "Initial reminder", remindAt: now, createdAt: now)
        try await database.tasks.create(task)
        try await database.reminders.create(reminder)

        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }

        await waitForTodayViewModel(viewModel) { $0.allTasks.count == 1 && $0.allReminders.count == 1 }
        #expect(viewModel.allTasks.map(\.id) == [task.id])
        #expect(viewModel.allReminders.map(\.id) == [reminder.id])

        let addedTask = TaskItem(title: "Added", dueAt: dueAt, createdAt: now.addingTimeInterval(1))
        let addedReminder = Reminder(title: "Added reminder", remindAt: now.addingTimeInterval(1), createdAt: now)
        try await database.tasks.create(addedTask)
        try await database.reminders.create(addedReminder)
        await waitForTodayViewModel(viewModel) {
            $0.allTasks.contains(where: { $0.id == addedTask.id }) &&
                $0.allReminders.contains(where: { $0.id == addedReminder.id })
        }

        var changedTask = try #require(try await database.tasks.fetch(id: task.id))
        changedTask.title = "Updated"
        _ = try await database.tasks.update(changedTask, at: now.addingTimeInterval(2))
        var changedReminder = try #require(try await database.reminders.fetch(id: reminder.id))
        changedReminder.title = "Updated reminder"
        _ = try await database.reminders.update(changedReminder)
        await waitForTodayViewModel(viewModel) {
            $0.allTasks.first(where: { $0.id == task.id })?.title == "Updated" &&
                $0.allReminders.first(where: { $0.id == reminder.id })?.title == "Updated reminder"
        }

        viewModel.selectTask(task.id)
        _ = try await database.tasks.setStatus(.done, for: task.id, at: now.addingTimeInterval(3))
        await waitForTodayViewModel(viewModel) { $0.allTasks.first(where: { $0.id == task.id })?.status == .done }
        #expect(viewModel.completedTodayTasks.map(\.id) == [task.id])

        let dismissed = try await database.reminders.dismiss(id: reminder.id)
        #expect(dismissed.isDismissed)
        await waitForTodayViewModel(viewModel) { $0.allReminders.first(where: { $0.id == reminder.id })?.isDismissed == true }
        #expect(!viewModel.todayReminders.contains(where: { $0.id == reminder.id }))

        try await database.tasks.delete(id: task.id)
        try await database.reminders.delete(id: addedReminder.id)
        await waitForTodayViewModel(viewModel) {
            !$0.allTasks.contains(where: { $0.id == task.id }) &&
                !$0.allReminders.contains(where: { $0.id == addedReminder.id })
        }
        #expect(viewModel.selectedTaskId == nil)
    }

    @Test("partitions task dates and statuses consistently with the sidebar count")
    @MainActor
    func taskDatePartitioning() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let yesterday = todayViewModelTestDate(2026, 4, 23, hour: 12, calendar: calendar)
        let todayStart = calendar.startOfDay(for: now)
        let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: todayStart)!
        let todayNineAM = todayViewModelTestDate(2026, 4, 24, hour: 9, calendar: calendar)
        let tasks = [
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000001"), title: "Overdue later sort", dueAt: yesterday, sortOrder: 5, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000002"), title: "Overdue earlier sort", dueAt: yesterday, sortOrder: 1, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000013"), title: "Overdue ID 13", dueAt: yesterday, sortOrder: 2, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000014"), title: "Overdue ID 14", dueAt: yesterday, sortOrder: 2, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000003"), title: "Due at midnight", dueAt: todayStart, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000004"), title: "Due at 9 AM", dueAt: todayNineAM, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000005"), title: "Due later today", dueAt: now, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000006"), title: "Due tomorrow", dueAt: tomorrowStart, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000007"), title: "Undated", createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000008"), title: "Completed overdue", status: .done, dueAt: yesterday, completedAt: now.addingTimeInterval(-60), createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000009"), title: "Completed today", status: .done, dueAt: tomorrowStart, completedAt: now, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000010"), title: "Completed yesterday", status: .done, completedAt: yesterday, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000011"), title: "Completed at tomorrow", status: .done, completedAt: tomorrowStart, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000012"), title: "Done without completion date", status: .done, dueAt: now, createdAt: now),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000015"), title: "Completion update earlier", status: .done, completedAt: now, createdAt: now, updatedAt: now.addingTimeInterval(-20)),
            TaskItem(id: todayViewModelTestID("00000000-0000-0000-0000-000000000016"), title: "Completion update later", status: .done, completedAt: now, createdAt: now, updatedAt: now.addingTimeInterval(-10)),
        ]
        for task in tasks {
            try await database.tasks.create(task)
        }

        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        #expect(viewModel.overdueTasks.map(\.title) == [
            "Overdue earlier sort", "Overdue ID 13", "Overdue ID 14", "Overdue later sort",
        ])
        #expect(viewModel.dueTodayTasks.map(\.title) == ["Due at midnight", "Due at 9 AM", "Due later today"])
        #expect(viewModel.completedTodayTasks.map(\.title) == [
            "Completed today", "Completion update later", "Completion update earlier", "Completed overdue",
        ])
        #expect(viewModel.dueTodayTasks.contains(where: { $0.id == tasks[5].id }))
        #expect(viewModel.overdueTasks.allSatisfy { $0.status != .done })

        let overdueIDs = Set(viewModel.overdueTasks.map(\.id))
        let dueTodayIDs = Set(viewModel.dueTodayTasks.map(\.id))
        #expect(overdueIDs.isDisjoint(with: dueTodayIDs))
        #expect(overdueIDs.union(dueTodayIDs).count == viewModel.overdueTasks.count + viewModel.dueTodayTasks.count)
        let sidebarCount = SidebarCounts.compute(
            activeTasks: viewModel.allTasks,
            noteCount: 0,
            referenceDate: now,
            calendar: calendar).today
        #expect(viewModel.overdueTasks.count + viewModel.dueTodayTasks.count == sidebarCount)
        #expect(viewModel.remainingTaskCount == sidebarCount)
        #expect(!viewModel.isAgendaClear)

        let expectedOverdueIDs = [tasks[1].id, tasks[2].id, tasks[3].id, tasks[0].id]
        #expect(viewModel.overdueTasks.map(\.id) == expectedOverdueIDs)
        #expect(viewModel.dueTodayTasks.map(\.id).contains(tasks[5].id))
        #expect(viewModel.completedTodayTasks.map(\.id) == [tasks[10].id, tasks[15].id, tasks[14].id, tasks[9].id])
        #expect(viewModel.formattedDateSubtitle(locale: Locale(identifier: "en_US")) == "Friday, April 24")
    }

    @Test("progress is hidden for an empty day and a day with only reminders")
    @MainActor
    func progressWithoutTasks() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        #expect(viewModel.progress.completedCount == 0)
        #expect(viewModel.progress.totalCount == 0)
        #expect(viewModel.progress.fraction == 0)
        #expect(!viewModel.progress.isVisible)
        #expect(!viewModel.progress.isComplete)
        #expect(viewModel.progress.label == "0 of 0 done")

        try await database.reminders.create(Reminder(title: "Reminder only", remindAt: now, createdAt: now))
        await viewModel.refresh()
        #expect(viewModel.todayReminders.count == 1)
        #expect(viewModel.progress.completedCount == 0)
        #expect(viewModel.progress.totalCount == 0)
        #expect(viewModel.progress.fraction == 0)
        #expect(!viewModel.progress.isVisible)
        #expect(!viewModel.progress.isComplete)
        #expect(viewModel.progress.label == "0 of 0 done")
    }

    @Test("progress counts active and completed today tasks but excludes other tasks")
    @MainActor
    func partialProgress() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let yesterday = todayViewModelTestDate(2026, 4, 23, hour: 12, calendar: calendar)
        let tomorrow = todayViewModelTestDate(2026, 4, 25, hour: 12, calendar: calendar)
        let tasks = [
            TaskItem(title: "Overdue", dueAt: yesterday, createdAt: now),
            TaskItem(title: "Due today", dueAt: DueDateFormatter.endOfDay(for: now, calendar: calendar), createdAt: now),
            TaskItem(title: "Completed today", status: .done, completedAt: now, createdAt: now),
            TaskItem(title: "Due tomorrow", dueAt: tomorrow, createdAt: now),
            TaskItem(title: "Undated", createdAt: now),
        ]
        for task in tasks {
            try await database.tasks.create(task)
        }

        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        #expect(viewModel.overdueTasks.count == 1)
        #expect(viewModel.dueTodayTasks.count == 1)
        #expect(viewModel.completedTodayTasks.count == 1)
        #expect(viewModel.progress.completedCount == 1)
        #expect(viewModel.progress.totalCount == 3)
        #expect(viewModel.progress.fraction == 1.0 / 3.0)
        #expect(viewModel.progress.isVisible)
        #expect(!viewModel.progress.isComplete)
        #expect(viewModel.progress.label == "1 of 3 done")
    }

    @Test("progress is complete when all remaining overdue and due-today tasks are done")
    @MainActor
    func allTasksCompleteProgress() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let overdue = TaskItem(
            title: "Overdue",
            dueAt: todayViewModelTestDate(2026, 4, 23, hour: 12, calendar: calendar),
            createdAt: now)
        let dueToday = TaskItem(
            title: "Due today",
            dueAt: DueDateFormatter.endOfDay(for: now, calendar: calendar),
            createdAt: now)
        try await database.tasks.create(overdue)
        try await database.tasks.create(dueToday)

        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()
        _ = try #require(await viewModel.toggleCompletion(for: overdue))
        _ = try #require(await viewModel.toggleCompletion(for: dueToday))
        await viewModel.refresh()

        #expect(viewModel.progress.completedCount == 2)
        #expect(viewModel.progress.totalCount == 2)
        #expect(viewModel.progress.fraction == 1.0)
        #expect(viewModel.progress.isVisible)
        #expect(viewModel.progress.isComplete)
        #expect(viewModel.progress.label == "2 of 2 done")
    }

    @Test("undoing completion lowers progress without changing its total")
    @MainActor
    func undoCompletionProgress() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let overdue = TaskItem(
            title: "Overdue",
            dueAt: todayViewModelTestDate(2026, 4, 23, hour: 12, calendar: calendar),
            createdAt: now)
        let dueToday = TaskItem(
            title: "Due today",
            dueAt: DueDateFormatter.endOfDay(for: now, calendar: calendar),
            createdAt: now)
        try await database.tasks.create(overdue)
        try await database.tasks.create(dueToday)

        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()
        let completedOverdue = try #require(await viewModel.toggleCompletion(for: overdue))
        _ = try #require(await viewModel.toggleCompletion(for: dueToday))
        await viewModel.refresh()
        let completeProgress = viewModel.progress
        #expect(completeProgress.completedCount == 2)
        #expect(completeProgress.totalCount == 2)
        #expect(completeProgress.fraction == 1.0)
        #expect(completeProgress.isComplete)

        _ = try #require(await viewModel.toggleCompletion(for: completedOverdue))
        await viewModel.refresh()
        #expect(viewModel.progress.completedCount == completeProgress.completedCount - 1)
        #expect(viewModel.progress.totalCount == completeProgress.totalCount)
        #expect(viewModel.progress.fraction == 0.5)
        #expect(viewModel.progress.isVisible)
        #expect(!viewModel.progress.isComplete)
        #expect(viewModel.progress.label == "1 of 2 done")
    }

    @Test("today reminders filter and sort by time, and resolve linked task titles")
    @MainActor
    func remindersAndLinkedTasks() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let yesterday = todayViewModelTestDate(2026, 4, 23, hour: 12, calendar: calendar)
        let tomorrow = todayViewModelTestDate(2026, 4, 25, hour: 12, calendar: calendar)
        let linkedTask = TaskItem(title: "Future linked task", dueAt: tomorrow, createdAt: now)
        try await database.tasks.create(linkedTask)
        let early = Reminder(id: todayViewModelTestID("00000000-0000-0000-0000-000000000021"), taskId: linkedTask.id, title: "Early", remindAt: now.addingTimeInterval(-3600), createdAt: now)
        let tiedOlder = Reminder(id: todayViewModelTestID("00000000-0000-0000-0000-000000000022"), title: "Tied older", remindAt: now, createdAt: now.addingTimeInterval(-2))
        let tiedFirstID = Reminder(id: todayViewModelTestID("00000000-0000-0000-0000-000000000023"), title: "ID second", remindAt: now, createdAt: now)
        let tiedSecondID = Reminder(id: todayViewModelTestID("00000000-0000-0000-0000-000000000024"), title: "ID first", remindAt: now, createdAt: now)
        let yesterdayReminder = Reminder(title: "Yesterday", remindAt: yesterday, createdAt: now)
        let tomorrowReminder = Reminder(title: "Tomorrow", remindAt: tomorrow, createdAt: now)
        let dismissedReminder = Reminder(title: "Dismissed", remindAt: now, isDismissed: true, createdAt: now)
        for reminder in [early, tiedOlder, tiedFirstID, tiedSecondID, yesterdayReminder, tomorrowReminder, dismissedReminder] {
            try await database.reminders.create(reminder)
        }

        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        #expect(viewModel.todayReminders.map(\.id) == [early.id, tiedOlder.id, tiedFirstID.id, tiedSecondID.id])
        #expect(viewModel.linkedTaskTitle(for: early) == "Future linked task")
        #expect(viewModel.linkedTaskTitle(for: tiedOlder) == nil)
        #expect(viewModel.remainingItemCount == 4)
        #expect(!viewModel.isAgendaClear)

        let dismissed = await viewModel.dismissReminder(id: early.id)
        #expect(dismissed?.isDismissed == true)
        #expect(viewModel.errorMessage == nil)
        await viewModel.refresh()
        #expect(!viewModel.todayReminders.contains(where: { $0.id == early.id }))
    }

    @Test("quick add trims and persists an end-of-day task due today")
    @MainActor
    func inlineQuickAdd() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, minute: 30, calendar: calendar)
        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }
        await waitForTodayViewModel(viewModel) { $0.allTasks.isEmpty }
        #expect(viewModel.remainingTaskCount == 0)
        #expect(viewModel.remainingItemCount == 0)
        #expect(viewModel.isAgendaClear)

        viewModel.quickAddTitle = "  \n  "
        #expect(await viewModel.addQuickTask() == nil)
        #expect(viewModel.quickAddTitle == "  \n  ")

        viewModel.quickAddTitle = "  New task \n"
        let created = try #require(await viewModel.addQuickTask())
        #expect(created.title == "New task")
        #expect(created.status == .todo)
        #expect(created.dueAt == DueDateFormatter.endOfDay(for: now, calendar: calendar))
        #expect(created.createdAt == now)
        #expect(created.updatedAt == now)
        #expect(viewModel.quickAddTitle.isEmpty)
        await waitForTodayViewModel(viewModel) { $0.dueTodayTasks.contains(where: { $0.id == created.id }) }
        #expect(viewModel.dueTodayTasks.map(\.id) == [created.id])
        #expect(try await database.tasks.fetch(id: created.id) == created)

        let explicit = await viewModel.addQuickTask("  Explicit  ")
        #expect(explicit?.title == "Explicit")
        #expect(viewModel.quickAddTitle.isEmpty)
    }

    @Test("completion and explicit status move tasks between active and completed sections")
    @MainActor
    func completionTransitions() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let overdueDate = todayViewModelTestDate(2026, 4, 23, hour: 12, calendar: calendar)
        let overdue = TaskItem(title: "Overdue", dueAt: overdueDate, createdAt: now)
        let dueToday = TaskItem(title: "Today", dueAt: DueDateFormatter.endOfDay(for: now, calendar: calendar), createdAt: now)
        try await database.tasks.create(overdue)
        try await database.tasks.create(dueToday)
        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        let completedOverdue = try #require(await viewModel.toggleCompletion(for: overdue))
        #expect(completedOverdue.status == .done)
        #expect(completedOverdue.completedAt == now)
        await viewModel.refresh()
        #expect(viewModel.overdueTasks.isEmpty)
        #expect(viewModel.completedTodayTasks.map(\.id) == [overdue.id])

        let reopened = try #require(await viewModel.toggleCompletion(for: completedOverdue))
        #expect(reopened.status == .todo)
        #expect(reopened.completedAt == nil)
        await viewModel.refresh()
        #expect(viewModel.overdueTasks.map(\.id) == [overdue.id])
        #expect(viewModel.completedTodayTasks.isEmpty)

        let explicitlyDone = try #require(await viewModel.setStatus(.done, for: dueToday.id))
        #expect(explicitlyDone.completedAt == now)
        await viewModel.refresh()
        #expect(viewModel.dueTodayTasks.isEmpty)
        #expect(viewModel.completedTodayTasks.map(\.id) == [dueToday.id])

        let explicitlyInProgress = try #require(await viewModel.setStatus(.inProgress, for: dueToday.id))
        #expect(explicitlyInProgress.completedAt == nil)
        await viewModel.refresh()
        #expect(viewModel.dueTodayTasks.map(\.id) == [dueToday.id])
        #expect(viewModel.completedTodayTasks.isEmpty)
    }

    @Test("inspector edits, deletion, missing IDs, and selection cleanup behave correctly")
    @MainActor
    func inspectorEditingErrorsAndSelection() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 14, minute: 30, calendar: calendar)
        let task = TaskItem(title: "Original", createdAt: now)
        try await database.tasks.create(task)
        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        #expect((await viewModel.updateTitle("  Renamed  ", for: task.id))?.title == "Renamed")
        #expect((await viewModel.updateDetails("Details", for: task.id))?.details == "Details")
        #expect((await viewModel.updatePriority(.high, for: task.id))?.priority == .high)
        let selectedDate = todayViewModelTestDate(2026, 4, 24, hour: 9, calendar: calendar)
        #expect((await viewModel.updateDueDate(selectedDate, for: task.id))?.dueAt == DueDateFormatter.endOfDay(for: selectedDate, calendar: calendar))
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        #expect((await viewModel.applyDuePreset(.tomorrow, for: task.id))?.dueAt == DueDateFormatter.endOfDay(for: tomorrow, calendar: calendar))
        #expect((await viewModel.applyDuePreset(.today, for: task.id))?.dueAt == DueDateFormatter.endOfDay(for: now, calendar: calendar))
        #expect((await viewModel.applyDuePreset(.none, for: task.id))?.dueAt == nil)
        #expect(viewModel.errorMessage == nil)

        let missingID = UUID()
        #expect(await viewModel.updateTitle("Missing", for: missingID) == nil)
        #expect(viewModel.errorMessage == "Task could not be found.")
        #expect(await viewModel.setStatus(.done, for: missingID) == nil)
        #expect(viewModel.errorMessage == "Could not update task status. Please try again.")
        #expect(await viewModel.dismissReminder(id: missingID) == nil)
        #expect(viewModel.errorMessage == "Could not dismiss reminder. Please try again.")
        #expect(await viewModel.updateTitle("Final", for: task.id)?.title == "Final")
        #expect(viewModel.errorMessage == nil)

        viewModel.selectTask(task.id)
        #expect(viewModel.selectedTask?.id == task.id)
        await viewModel.deleteTask(id: task.id)
        #expect(viewModel.selectedTaskId == nil)
        #expect(viewModel.selectedTask == nil)
        #expect(try await database.tasks.fetch(id: task.id) == nil)

        let externallyDeleted = TaskItem(title: "External", createdAt: now)
        try await database.tasks.create(externallyDeleted)
        viewModel.selectTask(externallyDeleted.id)
        await viewModel.refresh()
        #expect(viewModel.selectedTask?.id == externallyDeleted.id)
        try await database.tasks.delete(id: externallyDeleted.id)
        await viewModel.refresh()
        #expect(viewModel.selectedTaskId == nil)
    }

    @Test("task reminders update active state immediately through add, snooze, dismiss, and delete")
    @MainActor
    func taskReminderActions() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = todayViewModelTestCalendar()
        let now = todayViewModelTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let task = TaskItem(title: "Today task", createdAt: now)
        try await database.tasks.create(task)
        let viewModel = TodayViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        let added = try #require(await viewModel.addReminder(for: task.id, remindAt: now.addingTimeInterval(3600)))
        #expect(added.title == "Today task")
        #expect(added.taskId == task.id)
        #expect(viewModel.activeReminders(for: task.id).map(\.id) == [added.id])
        #expect(viewModel.todayReminders.map(\.id) == [added.id])

        var fired = added
        fired.firedAt = now
        fired.isDismissed = true
        _ = try await database.reminders.update(fired)
        let snoozed = try #require(await viewModel.snoozeReminder(id: added.id, preset: .in15Minutes))
        #expect(snoozed.remindAt == now.addingTimeInterval(15 * 60))
        #expect(snoozed.firedAt == nil)
        #expect(!snoozed.isDismissed)
        #expect(viewModel.activeReminders(for: task.id).map(\.id) == [added.id])

        #expect(await viewModel.dismissReminder(id: added.id)?.isDismissed == true)
        #expect(viewModel.activeReminders(for: task.id).isEmpty)
        #expect(viewModel.todayReminders.isEmpty)
        let removable = try #require(await viewModel.addReminder(for: task.id, title: "Remove", remindAt: now.addingTimeInterval(7200)))
        await viewModel.deleteReminder(id: removable.id)
        #expect(try await database.reminders.fetch(id: removable.id) == nil)
        #expect(!viewModel.allReminders.contains(where: { $0.id == removable.id }))
    }
}

@MainActor
private func waitForTodayViewModel(
    _ viewModel: TodayViewModel,
    until condition: (TodayViewModel) -> Bool
) async {
    for _ in 0..<200 {
        if condition(viewModel) { return }
        try? await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out waiting for TodayViewModel state")
}
