import Foundation
import Testing
@testable import Taskify

private func tasksViewModelTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func tasksViewModelTestDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    hour: Int = 0,
    minute: Int = 0,
    calendar: Calendar
) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Suite("TasksViewModel")
struct TasksViewModelTests {
    @Test("observation publishes initial tasks and reacts to creation, updates, and deletion")
    @MainActor
    func reactiveObservation() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let activeTask = TaskItem(title: "Active", createdAt: now)
        let otherTask = TaskItem(title: "Other", createdAt: now.addingTimeInterval(1))
        try await database.tasks.create(activeTask)
        try await database.tasks.create(otherTask)

        let viewModel = TasksViewModel(store: database.tasks, nowProvider: { now }, calendar: calendar)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }

        await waitForViewModel(viewModel) { $0.allTasks.count == 2 }
        #expect(viewModel.allTasks.map(\.id) == [activeTask.id, otherTask.id])
        #expect(viewModel.filteredTasks.map(\.id) == [activeTask.id, otherTask.id])
        #expect(viewModel.activeCount == 2)

        let addedTask = TaskItem(title: "Added", createdAt: now.addingTimeInterval(2))
        try await database.tasks.create(addedTask)
        await waitForViewModel(viewModel) { $0.allTasks.contains(where: { $0.id == addedTask.id }) }
        #expect(viewModel.filteredTasks.count == 3)
        #expect(viewModel.totalCount == 3)

        _ = try await database.tasks.setStatus(.done, for: activeTask.id, at: now.addingTimeInterval(10))
        await waitForViewModel(viewModel) { $0.completedCount == 1 }
        #expect(viewModel.filteredTasks.map(\.id) == [otherTask.id, addedTask.id])
        #expect(viewModel.count(for: .completed) == 1)

        try await database.tasks.delete(id: otherTask.id)
        await waitForViewModel(viewModel) { $0.allTasks.count == 2 && !$0.allTasks.contains(where: { $0.id == otherTask.id }) }
        #expect(viewModel.totalCount == 2)
        #expect(viewModel.activeCount == 1)
    }

    @Test("filters preserve active and all order while completed tasks sort by recency")
    @MainActor
    func filteringAndCounts() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let tiedCompletion = now.addingTimeInterval(-100)
        let tasks = [
            TaskItem(title: "Todo", status: .todo, createdAt: now),
            TaskItem(title: "In progress", status: .inProgress, createdAt: now.addingTimeInterval(1)),
            TaskItem(title: "Old completion", status: .done, completedAt: now.addingTimeInterval(-200), createdAt: now.addingTimeInterval(2)),
            TaskItem(title: "New completion", status: .done, completedAt: now, createdAt: now.addingTimeInterval(3)),
            TaskItem(title: "Tied older update", status: .done, completedAt: tiedCompletion, createdAt: now.addingTimeInterval(4), updatedAt: now.addingTimeInterval(-20)),
            TaskItem(title: "Tied newer update", status: .done, completedAt: tiedCompletion, createdAt: now.addingTimeInterval(5), updatedAt: now.addingTimeInterval(-10)),
        ]
        for task in tasks {
            try await database.tasks.create(task)
        }

        let viewModel = TasksViewModel(store: database.tasks, calendar: calendar)
        await viewModel.refresh()
        let observedOrder = viewModel.allTasks.map(\.id)

        #expect(viewModel.filteredTasks.map(\.title) == ["Todo", "In progress"])
        #expect(viewModel.activeCount == 2)
        #expect(viewModel.completedCount == 4)
        #expect(viewModel.totalCount == 6)
        #expect(viewModel.currentFilterCount == 2)
        #expect(viewModel.count(for: .active) == 2)
        #expect(viewModel.count(for: .completed) == 4)
        #expect(viewModel.count(for: .all) == 6)

        viewModel.filter = .completed
        #expect(viewModel.filteredTasks.map(\.title) == [
            "New completion", "Tied newer update", "Tied older update", "Old completion",
        ])
        #expect(viewModel.currentFilterCount == 4)

        viewModel.filter = .all
        #expect(viewModel.filteredTasks.map(\.id) == observedOrder)
        #expect(viewModel.currentFilterCount == 6)
        #expect(TaskFilter.allCases.map(\.title) == ["Active", "Completed", "All"])
        #expect(TaskDuePreset.allCases.map(\.title) == ["None", "Today", "Tomorrow"])
    }

    @Test("quick-add trims input, ignores blanks, persists, clears the field, and returns to active")
    @MainActor
    func inlineQuickAdd() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let completedTask = TaskItem(title: "Done", status: .done, completedAt: now, createdAt: now)
        try await database.tasks.create(completedTask)
        let viewModel = TasksViewModel(store: database.tasks, nowProvider: { now }, calendar: calendar)
        await viewModel.refresh()

        viewModel.filter = .completed
        viewModel.quickAddTitle = "  \n  "
        #expect(await viewModel.addQuickTask() == nil)
        #expect(viewModel.quickAddTitle == "  \n  ")
        #expect(viewModel.filter == .completed)

        viewModel.quickAddTitle = "  New task \n"
        let created = await viewModel.addQuickTask()
        #expect(created?.title == "New task")
        #expect(created?.status == .todo)
        #expect(created?.createdAt == now)
        #expect(created?.updatedAt == now)
        #expect(viewModel.quickAddTitle.isEmpty)
        #expect(viewModel.filter == .active)
        #expect(try await database.tasks.fetch(id: try #require(created?.id))?.title == "New task")

        let explicit = await viewModel.addQuickTask("  Explicit  ")
        #expect(explicit?.title == "Explicit")
    }

    @Test("field editors trim titles, preserve no-ops, and normalize due dates and presets")
    @MainActor
    func fieldEditingAndDueDates() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, hour: 14, minute: 30, calendar: calendar)
        let task = TaskItem(title: "Original", createdAt: now)
        try await database.tasks.create(task)
        let viewModel = TasksViewModel(store: database.tasks, nowProvider: { now }, calendar: calendar)

        // This edit also verifies the latest-task fetch fallback before observation/refresh.
        let titled = await viewModel.updateTitle("  Renamed  ", for: task.id)
        #expect(titled?.title == "Renamed")
        #expect(await viewModel.updateTitle(" \n ", for: task.id) == nil)
        let persistedTitle = try await database.tasks.fetch(id: task.id)?.title
        #expect(persistedTitle == "Renamed")

        var externallyUpdated = try #require(try await database.tasks.fetch(id: task.id))
        externallyUpdated.details = "External update"
        let externalUpdateDate = now.addingTimeInterval(60)
        _ = try await database.tasks.update(externallyUpdated, at: externalUpdateDate)
        let unchanged = await viewModel.updateTitle("Renamed", for: task.id)
        #expect(unchanged?.updatedAt == externalUpdateDate)
        #expect(unchanged?.details == "External update")
        let detailed = await viewModel.updateDetails("Some details", for: task.id)
        #expect(detailed?.details == "Some details")
        let prioritized = await viewModel.updatePriority(.high, for: task.id)
        #expect(prioritized?.priority == .high)

        let selectedDate = tasksViewModelTestDate(2026, 4, 24, hour: 9, calendar: calendar)
        let dueToday = await viewModel.updateDueDate(selectedDate, for: task.id)
        let expectedToday = DueDateFormatter.endOfDay(for: selectedDate, calendar: calendar)
        #expect(dueToday?.dueAt == expectedToday)
        #expect(expectedToday > now)
        #expect(DueDateFormatter.format(expectedToday, relativeTo: now, calendar: calendar).urgency == .today)

        let noDueDate = await viewModel.applyDuePreset(.none, for: task.id)
        #expect(noDueDate?.dueAt == nil)
        let presetToday = await viewModel.applyDuePreset(.today, for: task.id)
        #expect(presetToday?.dueAt == DueDateFormatter.endOfDay(for: now, calendar: calendar))
        let presetTomorrow = await viewModel.applyDuePreset(.tomorrow, for: task.id)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        #expect(presetTomorrow?.dueAt == DueDateFormatter.endOfDay(for: tomorrow, calendar: calendar))
        #expect(await viewModel.updateDueDate(nil, for: task.id)?.dueAt == nil)

        let persisted = try await database.tasks.fetch(id: task.id)
        #expect(persisted?.details == "Some details")
        #expect(persisted?.priority == .high)
        #expect(persisted?.dueAt == nil)
    }

    @Test("completion toggles and explicit statuses maintain completedAt")
    @MainActor
    func statusTransitions() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let todo = TaskItem(title: "Todo", createdAt: now)
        let inProgress = TaskItem(title: "In progress", status: .inProgress, createdAt: now)
        try await database.tasks.create(todo)
        try await database.tasks.create(inProgress)
        let viewModel = TasksViewModel(store: database.tasks, nowProvider: { now }, calendar: calendar)

        let completedTodo = try #require(await viewModel.toggleCompletion(for: todo))
        #expect(completedTodo.status == .done)
        #expect(completedTodo.completedAt == now)
        let reopenedTodo = try #require(await viewModel.toggleCompletion(for: completedTodo))
        #expect(reopenedTodo.status == .todo)
        #expect(reopenedTodo.completedAt == nil)

        let completedInProgress = try #require(await viewModel.toggleCompletion(for: inProgress))
        #expect(completedInProgress.status == .done)
        #expect(completedInProgress.completedAt == now)

        let explicitlyTodo = try #require(await viewModel.setStatus(.todo, for: inProgress.id))
        #expect(explicitlyTodo.status == .todo)
        #expect(explicitlyTodo.completedAt == nil)
        let explicitlyInProgress = try #require(await viewModel.setStatus(.inProgress, for: inProgress.id))
        #expect(explicitlyInProgress.status == .inProgress)
        #expect(explicitlyInProgress.completedAt == nil)
        let explicitlyDone = try #require(await viewModel.setStatus(.done, for: inProgress.id))
        #expect(explicitlyDone.status == .done)
        #expect(explicitlyDone.completedAt == now)

        var edited = explicitlyDone
        edited.title = "  Kept complete  "
        edited.completedAt = nil
        let savedEditedTask = try #require(await viewModel.updateTask(edited))
        #expect(savedEditedTask.title == "Kept complete")
        #expect(savedEditedTask.completedAt == now)
        edited = savedEditedTask
        edited.status = .todo
        let reopenedEditedTask = try #require(await viewModel.updateTask(edited))
        #expect(reopenedEditedTask.completedAt == nil)

        #expect(await viewModel.setStatus(.done, for: UUID()) == nil)
        #expect(viewModel.errorMessage != nil)
        #expect(await viewModel.setStatus(.todo, for: todo.id) != nil)
        #expect(viewModel.errorMessage == nil)
    }

    @Test("deletion and external updates reconcile selected-task state")
    @MainActor
    func deletionAndSelectionCleanup() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, calendar: calendar)
        let selected = TaskItem(title: "Selected", createdAt: now)
        let unselected = TaskItem(title: "Unselected", createdAt: now.addingTimeInterval(1))
        let deletedUnselected = TaskItem(title: "Delete without selecting", createdAt: now.addingTimeInterval(2))
        try await database.tasks.create(selected)
        try await database.tasks.create(unselected)
        try await database.tasks.create(deletedUnselected)

        let viewModel = TasksViewModel(store: database.tasks, calendar: calendar)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }
        await waitForViewModel(viewModel) { $0.allTasks.count == 3 }

        viewModel.selectTask(selected.id)
        #expect(viewModel.selectedTask == selected)
        await viewModel.deleteTask(id: selected.id)
        #expect(viewModel.selectedTaskId == nil)
        #expect(viewModel.selectedTask == nil)
        await waitForViewModel(viewModel) { !$0.allTasks.contains(where: { $0.id == selected.id }) }

        viewModel.selectTask(unselected.id)
        await viewModel.deleteTask(id: deletedUnselected.id)
        #expect(viewModel.selectedTaskId == unselected.id)
        #expect(viewModel.selectedTask?.id == unselected.id)
        await waitForViewModel(viewModel) { !$0.allTasks.contains(where: { $0.id == deletedUnselected.id }) }

        try await database.tasks.delete(id: unselected.id)
        await waitForViewModel(viewModel) { $0.selectedTaskId == nil && $0.selectedTask == nil }
    }

    @Test("task-attached reminders are created, sorted, snoozed, dismissed, and deleted")
    @MainActor
    func reminderActions() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = tasksViewModelTestCalendar()
        let now = tasksViewModelTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let task = TaskItem(title: "Task title", createdAt: now)
        try await database.tasks.create(task)
        let first = Reminder(taskId: task.id, title: "First", remindAt: now.addingTimeInterval(7200), createdAt: now)
        let second = Reminder(taskId: task.id, title: "Second", remindAt: now.addingTimeInterval(3600), createdAt: now)
        let dismissed = Reminder(taskId: task.id, title: "Hidden", remindAt: now, isDismissed: true, createdAt: now)
        for reminder in [first, second, dismissed] { try await database.reminders.create(reminder) }

        let viewModel = TasksViewModel(
            store: database.tasks,
            nowProvider: { now },
            calendar: calendar,
            reminderStore: database.reminders)
        await viewModel.refresh()
        #expect(viewModel.activeReminders(for: task.id).map(\.id) == [second.id, first.id])

        let added = try #require(await viewModel.addReminder(for: task.id, title: "  Custom  ", remindAt: now.addingTimeInterval(1800)))
        #expect(added.title == "Custom")
        #expect(added.taskId == task.id)
        let fallbackTitle = try #require(await viewModel.addReminder(for: task.id, remindAt: now.addingTimeInterval(900)))
        #expect(fallbackTitle.title == "Task title")
        #expect(viewModel.allReminders.contains(where: { $0.id == fallbackTitle.id }))

        let snoozed = try #require(await viewModel.snoozeReminder(id: added.id, preset: .in1Hour))
        #expect(snoozed.remindAt == now.addingTimeInterval(3600))
        #expect(snoozed.firedAt == nil)
        #expect(!snoozed.isDismissed)
        let hidden = try #require(await viewModel.dismissReminder(id: fallbackTitle.id))
        #expect(hidden.isDismissed)
        #expect(!viewModel.activeReminders(for: task.id).contains(where: { $0.id == fallbackTitle.id }))

        await viewModel.deleteReminder(id: added.id)
        #expect(try await database.reminders.fetch(id: added.id) == nil)
        #expect(!viewModel.allReminders.contains(where: { $0.id == added.id }))
    }
}

@MainActor
private func waitForViewModel(
    _ viewModel: TasksViewModel,
    until condition: (TasksViewModel) -> Bool
) async {
    for _ in 0..<200 {
        if condition(viewModel) { return }
        try? await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out waiting for TasksViewModel state")
}
