import Foundation
import Testing
@testable import Taskify

private func calendarTestCalendar(firstWeekday: Int = 1) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.firstWeekday = firstWeekday
    calendar.locale = Locale(identifier: "en_US_POSIX")
    return calendar
}

private func calendarTestDate(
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

private func calendarTestID(_ value: String) -> UUID {
    UUID(uuidString: value)!
}

@Suite("CalendarViewModel")
struct CalendarViewModelTests {
    @Test("month grids have aligned five- or six-week geometry and accurate day flags")
    func monthGridGeometry() {
        let sundayCalendar = calendarTestCalendar(firstWeekday: 1)
        let february2026 = calendarTestDate(2026, 2, 1, calendar: sundayCalendar)
        let februaryGrid = CalendarMonthGrid.generate(
            for: february2026,
            referenceDate: calendarTestDate(2026, 2, 12, hour: 14, calendar: sundayCalendar),
            calendar: sundayCalendar)
        #expect(februaryGrid.weeks.count == 5)
        #expect(februaryGrid.days.count == 35)
        #expect(februaryGrid.days.first?.date == february2026)
        #expect(februaryGrid.days.last?.date == calendarTestDate(2026, 3, 7, calendar: sundayCalendar))
        #expect(februaryGrid.days.filter(\.isInDisplayedMonth).count == 28)
        #expect(februaryGrid.days.first?.isInDisplayedMonth == true)
        #expect(februaryGrid.days.last?.isInDisplayedMonth == false)
        #expect(februaryGrid.days.first(where: \.isToday)?.dayNumber == 12)
        #expect(februaryGrid.days.allSatisfy { $0.date == sundayCalendar.startOfDay(for: $0.date) })
        #expect(februaryGrid.weekdaySymbols == sundayCalendar.shortWeekdaySymbols)

        let leapGrid = CalendarMonthGrid.generate(
            for: calendarTestDate(2024, 2, 1, calendar: sundayCalendar),
            referenceDate: february2026,
            calendar: sundayCalendar)
        #expect(leapGrid.weeks.count == 5)
        #expect(leapGrid.days.filter(\.isInDisplayedMonth).count == 29)
        #expect(leapGrid.days.contains { $0.dayNumber == 29 && $0.isInDisplayedMonth })
        #expect(leapGrid.days.allSatisfy { !$0.isToday })

        let augustGrid = CalendarMonthGrid.generate(
            for: calendarTestDate(2026, 8, 1, calendar: sundayCalendar),
            referenceDate: february2026,
            calendar: sundayCalendar)
        #expect(augustGrid.weeks.count == 6)
        #expect(augustGrid.days.count == 42)

        let mondayCalendar = calendarTestCalendar(firstWeekday: 2)
        let marchGrid = CalendarMonthGrid.generate(
            for: calendarTestDate(2026, 3, 1, calendar: mondayCalendar),
            referenceDate: february2026,
            calendar: mondayCalendar)
        #expect(marchGrid.weeks.count == 6)
        #expect(marchGrid.days.count == 42)
        #expect(marchGrid.days.first?.date == calendarTestDate(2026, 2, 23, calendar: mondayCalendar))
        #expect(marchGrid.days[6].date == calendarTestDate(2026, 3, 1, calendar: mondayCalendar))
        #expect(marchGrid.weekdaySymbols.first == "Mon")
        #expect(marchGrid.weekdaySymbols.last == "Sun")

        let frenchSymbols = CalendarMonthGrid.weekdaySymbols(calendar: mondayCalendar, locale: Locale(identifier: "fr_FR"))
        #expect(frenchSymbols.count == 7)
        #expect(frenchSymbols.first == "lun.")
    }

    @Test("month stepping crosses years and overflow selection updates month and selection")
    @MainActor
    func monthNavigationAndSelection() throws {
        let database = try AppDatabase.inMemory()
        let calendar = calendarTestCalendar()
        let now = calendarTestDate(2026, 12, 17, hour: 13, calendar: calendar)
        let viewModel = CalendarViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        #expect(viewModel.displayedMonth == calendarTestDate(2026, 12, 1, calendar: calendar))
        #expect(viewModel.selectedDate == calendar.startOfDay(for: now))
        #expect(viewModel.isViewingCurrentMonth)
        #expect(viewModel.isTodaySelected)
        #expect(viewModel.formattedMonthSummary() == "No deadlines")

        viewModel.nextMonth()
        #expect(viewModel.displayedMonth == calendarTestDate(2027, 1, 1, calendar: calendar))
        viewModel.previousMonth()
        #expect(viewModel.displayedMonth == calendarTestDate(2026, 12, 1, calendar: calendar))
        viewModel.previousMonth()
        #expect(viewModel.displayedMonth == calendarTestDate(2026, 11, 1, calendar: calendar))

        let task = TaskItem(title: "Selection", dueAt: now, createdAt: now)
        viewModel.selectTask(task.id)
        viewModel.selectDate(calendarTestDate(2027, 1, 1, hour: 17, calendar: calendar))
        #expect(viewModel.selectedDate == calendarTestDate(2027, 1, 1, calendar: calendar))
        #expect(viewModel.displayedMonth == calendarTestDate(2027, 1, 1, calendar: calendar))
        #expect(viewModel.selectedTaskId == nil)
        #expect(!viewModel.isTodaySelected)
        #expect(viewModel.formattedSelectedDayHeading(locale: Locale(identifier: "en_US")).contains("2027"))

        viewModel.selectTask(task.id)
        viewModel.jumpToToday()
        #expect(viewModel.displayedMonth == calendarTestDate(2026, 12, 1, calendar: calendar))
        #expect(viewModel.selectedDate == calendar.startOfDay(for: now))
        #expect(viewModel.selectedTaskId == nil)
        #expect(viewModel.isViewingCurrentMonth)
        #expect(viewModel.isTodaySelected)

        viewModel.selectTask(task.id)
        viewModel.selectDate(calendarTestDate(2026, 12, 20, calendar: calendar))
        #expect(viewModel.selectedTaskId == nil)
        viewModel.selectTask(task.id)
        viewModel.selectDate(calendarTestDate(2026, 12, 20, hour: 23, calendar: calendar))
        #expect(viewModel.selectedTaskId == task.id)
        viewModel.clearSelection()
        #expect(viewModel.selectedTaskId == nil)
    }

    @Test("day buckets group and sort dated tasks and active reminders with month counts")
    @MainActor
    func dayGroupingAndMonthlySummary() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = calendarTestCalendar()
        let now = calendarTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let yesterday = calendarTestDate(2026, 4, 23, hour: 10, calendar: calendar)
        let todayDue = DueDateFormatter.endOfDay(for: now, calendar: calendar)
        let tasks = [
            TaskItem(id: calendarTestID("00000000-0000-0000-0000-000000000001"), title: "Later active", dueAt: todayDue, sortOrder: 2, createdAt: now),
            TaskItem(id: calendarTestID("00000000-0000-0000-0000-000000000002"), title: "Earlier active", dueAt: calendarTestDate(2026, 4, 24, hour: 9, calendar: calendar), sortOrder: 1, createdAt: now),
            TaskItem(id: calendarTestID("00000000-0000-0000-0000-000000000003"), title: "Completed", status: .done, dueAt: todayDue, completedAt: now, createdAt: now),
            TaskItem(title: "Overdue active", dueAt: yesterday, createdAt: now),
            TaskItem(title: "Completed overdue", status: .done, dueAt: yesterday, completedAt: yesterday, createdAt: now),
            TaskItem(title: "Only completed", status: .done, dueAt: calendarTestDate(2026, 4, 22, calendar: calendar), completedAt: now, createdAt: now),
            TaskItem(title: "Undated", createdAt: now),
            TaskItem(title: "Next month", dueAt: calendarTestDate(2026, 5, 1, calendar: calendar), createdAt: now),
        ]
        for task in tasks { try await database.tasks.create(task) }
        let reminders = [
            Reminder(id: calendarTestID("00000000-0000-0000-0000-000000000011"), title: "Late reminder", remindAt: calendarTestDate(2026, 4, 24, hour: 16, calendar: calendar), createdAt: now),
            Reminder(id: calendarTestID("00000000-0000-0000-0000-000000000012"), title: "Early reminder", remindAt: calendarTestDate(2026, 4, 24, hour: 9, calendar: calendar), createdAt: now),
            Reminder(title: "Yesterday reminder", remindAt: yesterday, createdAt: now),
            Reminder(title: "Dismissed", remindAt: now, isDismissed: true, createdAt: now),
            Reminder(title: "Next month reminder", remindAt: calendarTestDate(2026, 5, 2, calendar: calendar), createdAt: now),
        ]
        for reminder in reminders { try await database.reminders.create(reminder) }

        let viewModel = CalendarViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()
        let today = viewModel.daySummary(for: calendarTestDate(2026, 4, 24, hour: 22, calendar: calendar))
        #expect(today.date == calendar.startOfDay(for: now))
        #expect(today.tasks.map(\.title) == ["Earlier active", "Later active", "Completed"])
        #expect(today.unfinishedTaskCount == 2)
        #expect(today.completedTaskCount == 1)
        #expect(today.reminders.map(\.title) == ["Early reminder", "Late reminder"])
        #expect(today.reminderCount == 2)
        #expect(today.totalItemCount == 5)
        #expect(!today.isEmpty)
        #expect(!today.hasOverdueTasks)

        let yesterdaySummary = viewModel.daySummary(for: yesterday)
        #expect(yesterdaySummary.tasks.map(\.title) == ["Overdue active", "Completed overdue"])
        #expect(yesterdaySummary.hasOverdueTasks)
        let completedOnlyDay = viewModel.daySummary(for: calendarTestDate(2026, 4, 22, calendar: calendar))
        #expect(completedOnlyDay.tasks.map(\.title) == ["Only completed"])
        #expect(!completedOnlyDay.hasOverdueTasks)
        #expect(viewModel.daySummary(for: calendarTestDate(2026, 4, 21, calendar: calendar)).isEmpty)
        #expect(viewModel.daySummary(for: calendarTestDate(2026, 5, 1, calendar: calendar)).tasks.map(\.title) == ["Next month"])
        #expect(viewModel.allTasks.count == tasks.count)
        #expect(viewModel.displayedMonthTaskCount == 6)
        #expect(viewModel.displayedMonthUnfinishedTaskCount == 3)
        #expect(viewModel.displayedMonthReminderCount == 3)
        #expect(viewModel.formattedMonthSummary() == "6 tasks · 3 reminders")
        #expect(viewModel.linkedTaskTitle(for: reminders[0]) == nil)
        #expect(viewModel.formattedMonthTitle(locale: Locale(identifier: "en_US")) == "April 2026")
        #expect(viewModel.formattedSelectedDayHeading(locale: Locale(identifier: "en_US")).hasPrefix("Today · "))
        #expect(viewModel.formattedSelectedDayShort(locale: Locale(identifier: "en_US")) == "Apr 24")
    }

    @Test("observation reindexes external database changes and reconciles selection")
    @MainActor
    func reactiveObservationUpdatesDayBuckets() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = calendarTestCalendar()
        let now = calendarTestDate(2026, 4, 24, hour: 14, calendar: calendar)
        let date = DueDateFormatter.endOfDay(for: now, calendar: calendar)
        let task = TaskItem(title: "Observed", dueAt: date, createdAt: now)
        let reminder = Reminder(title: "Observed reminder", remindAt: now, createdAt: now)
        try await database.tasks.create(task)
        try await database.reminders.create(reminder)
        let viewModel = CalendarViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        viewModel.startObserving()
        defer { viewModel.stopObserving() }
        await waitForCalendarViewModel(viewModel) { $0.allTasks.count == 1 && $0.allReminders.count == 1 }
        #expect(viewModel.selectedDayTasks.map(\.id) == [task.id])
        #expect(viewModel.selectedDayReminders.map(\.id) == [reminder.id])

        let addedTask = TaskItem(title: "Added", dueAt: date, createdAt: now.addingTimeInterval(1))
        let addedReminder = Reminder(title: "Added reminder", remindAt: now.addingTimeInterval(1), createdAt: now)
        try await database.tasks.create(addedTask)
        try await database.reminders.create(addedReminder)
        await waitForCalendarViewModel(viewModel) {
            $0.daySummary(for: now).tasks.contains(where: { $0.id == addedTask.id }) &&
                $0.daySummary(for: now).reminders.contains(where: { $0.id == addedReminder.id })
        }
        viewModel.selectTask(task.id)
        try await database.tasks.delete(id: task.id)
        await waitForCalendarViewModel(viewModel) { !$0.allTasks.contains(where: { $0.id == task.id }) }
        #expect(viewModel.selectedTaskId == nil)
    }

    @Test("quick add uses the selected day, ignores blanks, and updates day summaries immediately")
    @MainActor
    func quickAddForSelectedDates() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = calendarTestCalendar()
        let now = calendarTestDate(2026, 4, 24, hour: 14, minute: 30, calendar: calendar)
        let viewModel = CalendarViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)

        viewModel.quickAddTitle = "  \n  "
        #expect(await viewModel.submitQuickAdd() == nil)
        #expect(viewModel.quickAddTitle == "  \n  ")

        viewModel.quickAddTitle = "  Today task  "
        let todayTask = try #require(await viewModel.submitQuickAdd())
        #expect(todayTask.title == "Today task")
        #expect(todayTask.status == .todo)
        #expect(todayTask.dueAt == DueDateFormatter.endOfDay(for: now, calendar: calendar))
        #expect(todayTask.createdAt == now)
        #expect(todayTask.updatedAt == now)
        #expect(viewModel.quickAddTitle.isEmpty)
        #expect(viewModel.selectedDayTasks.map(\.id) == [todayTask.id])
        #expect(viewModel.daySummary(for: now).tasks.map(\.id) == [todayTask.id])
        #expect(try await database.tasks.fetch(id: todayTask.id) == todayTask)

        let past = calendarTestDate(2026, 4, 20, hour: 11, calendar: calendar)
        viewModel.selectDate(past)
        let pastTask = try #require(await viewModel.submitQuickAdd(" Past task "))
        #expect(pastTask.dueAt == DueDateFormatter.endOfDay(for: past, calendar: calendar))
        #expect(viewModel.daySummary(for: past).tasks.map(\.id) == [pastTask.id])

        let future = calendarTestDate(2026, 5, 3, hour: 19, calendar: calendar)
        viewModel.selectDate(future)
        viewModel.quickAddTitle = "Future task"
        let futureTask = try #require(await viewModel.submitQuickAdd())
        #expect(futureTask.dueAt == DueDateFormatter.endOfDay(for: future, calendar: calendar))
        #expect(viewModel.quickAddTitle.isEmpty)
        #expect(viewModel.selectedDayTasks.map(\.id) == [futureTask.id])
        #expect(viewModel.errorMessage == nil)
    }

    @Test("completion, inspector edits, deletion, reminders, and missing IDs update state")
    @MainActor
    func mutationsAndErrors() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = calendarTestCalendar()
        let now = calendarTestDate(2026, 4, 24, hour: 14, minute: 30, calendar: calendar)
        let task = TaskItem(title: "Original", dueAt: DueDateFormatter.endOfDay(for: now, calendar: calendar), createdAt: now)
        let linked = TaskItem(title: "Linked task", createdAt: now)
        try await database.tasks.create(task)
        try await database.tasks.create(linked)
        let reminder = Reminder(taskId: linked.id, title: "Linked reminder", remindAt: now, createdAt: now)
        try await database.reminders.create(reminder)
        let viewModel = CalendarViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()
        #expect(viewModel.linkedTaskTitle(for: reminder) == "Linked task")

        let completed = try #require(await viewModel.toggleCompletion(for: task))
        #expect(completed.status == .done)
        #expect(completed.completedAt == now)
        #expect(viewModel.selectedDaySummary.completedTaskCount == 1)
        let reopened = try #require(await viewModel.toggleCompletion(for: completed))
        #expect(reopened.status == .todo)
        #expect(reopened.completedAt == nil)
        let explicitlyDone = try #require(await viewModel.setStatus(.done, for: task.id))
        #expect(explicitlyDone.status == .done)

        #expect((await viewModel.updateTitle("  Renamed  ", for: task.id))?.title == "Renamed")
        #expect((await viewModel.updateDetails("Details", for: task.id))?.details == "Details")
        #expect((await viewModel.updatePriority(.high, for: task.id))?.priority == .high)
        let selectedDay = calendarTestDate(2026, 4, 25, hour: 9, calendar: calendar)
        let changedDue = try #require(await viewModel.updateDueDate(selectedDay, for: task.id))
        #expect(changedDue.dueAt == DueDateFormatter.endOfDay(for: selectedDay, calendar: calendar))
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        #expect((await viewModel.applyDuePreset(.tomorrow, for: task.id))?.dueAt == DueDateFormatter.endOfDay(for: tomorrow, calendar: calendar))
        #expect((await viewModel.applyDuePreset(.today, for: task.id))?.dueAt == DueDateFormatter.endOfDay(for: now, calendar: calendar))
        #expect((await viewModel.applyDuePreset(.none, for: task.id))?.dueAt == nil)
        #expect(viewModel.errorMessage == nil)

        let dismissed = await viewModel.dismissReminder(id: reminder.id)
        #expect(dismissed?.isDismissed == true)
        #expect(viewModel.selectedDayReminders.isEmpty)
        #expect(viewModel.errorMessage == nil)

        viewModel.selectTask(linked.id)
        #expect(viewModel.selectedTask?.id == linked.id)
        await viewModel.deleteTask(id: linked.id)
        #expect(viewModel.selectedTaskId == nil)
        #expect(viewModel.selectedTask == nil)
        #expect(viewModel.linkedTaskTitle(for: reminder) == nil)
        #expect(try await database.tasks.fetch(id: linked.id) == nil)

        let missingID = UUID()
        #expect(await viewModel.updateTitle("Missing", for: missingID) == nil)
        #expect(viewModel.errorMessage == "Task could not be found.")
        #expect(await viewModel.setStatus(.done, for: missingID) == nil)
        #expect(viewModel.errorMessage == "Could not update task status. Please try again.")
        #expect(await viewModel.dismissReminder(id: missingID) == nil)
        #expect(viewModel.errorMessage == "Could not dismiss reminder. Please try again.")
        #expect(await viewModel.updateTitle("Renamed again", for: task.id)?.title == "Renamed again")
        #expect(viewModel.errorMessage == nil)
    }

    @Test("task reminders immediately reindex selected and future calendar days")
    @MainActor
    func taskReminderActionsReindexDays() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = calendarTestCalendar()
        let now = calendarTestDate(2026, 4, 24, hour: 14, minute: 30, calendar: calendar)
        let task = TaskItem(title: "Calendar task", createdAt: now)
        try await database.tasks.create(task)
        let viewModel = CalendarViewModel(
            taskStore: database.tasks,
            reminderStore: database.reminders,
            nowProvider: { now },
            calendar: calendar)
        await viewModel.refresh()

        let added = try #require(await viewModel.addReminder(for: task.id, title: "  Check in  ", remindAt: now.addingTimeInterval(3600)))
        #expect(added.title == "Check in")
        #expect(viewModel.activeReminders(for: task.id).map(\.id) == [added.id])
        #expect(viewModel.selectedDayReminders.map(\.id) == [added.id])

        var fired = added
        fired.firedAt = now
        fired.isDismissed = true
        _ = try await database.reminders.update(fired)
        let snoozed = try #require(await viewModel.snoozeReminder(id: added.id, preset: .tomorrowMorning9AM))
        let tomorrow = calendarTestDate(2026, 4, 25, hour: 9, calendar: calendar)
        #expect(snoozed.remindAt == tomorrow)
        #expect(snoozed.firedAt == nil)
        #expect(!snoozed.isDismissed)
        #expect(viewModel.daySummary(for: now).reminders.isEmpty)
        #expect(viewModel.daySummary(for: tomorrow).reminders.map(\.id) == [added.id])
        #expect(viewModel.activeReminders(for: task.id).map(\.id) == [added.id])

        #expect(await viewModel.dismissReminder(id: added.id)?.isDismissed == true)
        #expect(viewModel.daySummary(for: tomorrow).reminders.isEmpty)
        let removable = try #require(await viewModel.addReminder(for: task.id, remindAt: now.addingTimeInterval(7200)))
        #expect(viewModel.daySummary(for: now).reminders.map(\.id) == [removable.id])
        await viewModel.deleteReminder(id: removable.id)
        #expect(try await database.reminders.fetch(id: removable.id) == nil)
        #expect(viewModel.daySummary(for: now).reminders.isEmpty)
    }
}

@MainActor
private func waitForCalendarViewModel(
    _ viewModel: CalendarViewModel,
    until condition: (CalendarViewModel) -> Bool
) async {
    for _ in 0..<200 {
        if condition(viewModel) { return }
        try? await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out waiting for CalendarViewModel state")
}
